import Foundation

/// How a clean-up may end, as far as its music is concerned.
public enum MusicEnding: Sendable, CaseIterable {
    /// There is really more room.
    case free
    /// Everything lies in the Trash, and its room is not free yet.
    case trash
    /// It is over, and there is no more room than before.
    case nothing
    /// The person has stopped it.
    case stopped
}

/// What is played: the finished piece, and the few moments that are heard on their own. The files are in `Resources/Music`.
public enum MusicSound: Hashable, Sendable {
    /// The piece itself, 72 bars. It is over sharply, and what rings after it is `last`.
    case piece
    /// The three rising notes before the light.
    case question
    /// The first beat of a clean-up.
    case opening
    /// A breath drawn in, for work too short for a rise of the piece.
    case breath
    /// The question again, going down: no more room.
    case unanswered
    /// Three quiet notes: stopped.
    case calm
    /// What is left ringing where the music leaves the piece, by its place in `rings`.
    case ring(Int)
    /// The same after bar 72.
    case last

    /// Bar, first step and number of steps. The drops stand on the same eight chords, so one round of them is enough.
    static let rings: [(bar: Double, at: Int, long: Int)] = [
        (4, 217, 36), (8, 254, 36), (10, 291, 18), (12, 310, 36), (14, 347, 18), (16, 366, 18), (18, 385, 18), (19.5, 404, 18), (20, 423, 18),
        (29, 442, 18), (30, 461, 18), (31, 480, 18), (32, 499, 18), (33, 518, 18), (34, 537, 18), (35, 556, 18), (36, 575, 18), (38, 594, 18), (40, 613, 18), (44, 632, 36),
        (46, 669, 18), (47.5, 688, 18), (48, 707, 18), (62, 726, 18), (63, 745, 18), (65, 764, 24),
    ]
    static func ring(before z: Double) -> MusicSound {
        let isDrop = z > 20 && z < 36 || z > 48 && z < 62, bar = isDrop ? Double(29 + (Int(z.rounded(.up)) - 21) % 8) : z
        // The nearest, of two the earlier one.
        return .ring(rings.indices.min { abs(rings[$0].bar - bar) < abs(rings[$1].bar - bar) }!)
    }

    /// A sixteenth of a bar, in frames. All that is played besides the piece lies one after another in one file, on these steps.
    static let step = 6400
    /// Where it is, in frames.
    var place: (file: String, from: Int, long: Int) {
        func at(_ from: Int, _ long: Int) -> (String, Int, Int) { ("Cubeam-yol", from * Self.step, long * Self.step) }
        return switch self {
        case .piece: ("Cubeam", 0, 72 * 16 * Self.step)
        case .question: at(1, 24)
        case .opening: at(26, 24)
        case .breath: at(51, 35)
        case .unanswered: at(87, 80)
        case .calm: at(168, 48)
        case .ring(let i): at(Self.rings[i].at, Self.rings[i].long)
        case .last: at(789, 45)
        }
    }
    public static let files = ["Cubeam", "Cubeam-yol"]
    var length: Double { Double(place.long) / MusicScore.rate }
}

/// One sound with its beginning, its end and how loud it is on the way. All times are seconds of the music's own clock.
public struct MusicVoice: Sendable {
    public let id: Int, sound: MusicSound
    /// Where in its file it begins, and when.
    public let from: Double, start: Double
    /// Heard until then at the most.
    public fileprivate(set) var end = Double.infinity
    /// Decibels. In the piece they are added to what the bar has, see `MusicScore.loud`.
    let level: Double
    /// Taken away from what is heard, and not added to it.
    fileprivate(set) var isTaken = false
    /// The bar at which the piece was entered, and when that bar begins.
    let bar: Double?, at: Double
    fileprivate(set) var rise: ClosedRange<Double>?
    fileprivate(set) var fall: ClosedRange<Double>?
    /// Dies away from then on, quicker or slower.
    fileprivate(set) var decay: (from: Double, tau: Double)?
    /// From then on eleven decibels quieter within a bar, as if somebody walked away.
    fileprivate(set) var dimmed: Double?
    /// Heard behind the door that closes when the work is stopped, or in front of it.
    public fileprivate(set) var isBehindDoor = true
    /// Belongs to a clean-up that is over: it only fades out.
    fileprivate var isLeft = false

    static let dim = -11.0
    func low(_ t: Double) -> Double { dimmed.map { Self.dim * min(1, max(0, (t - $0) / MusicScore.bar)) } ?? 0 }

    public func gain(_ t: Double) -> Float {
        guard t >= start, t < end else { return 0 }
        let db = low(t) + level + (bar.map { MusicScore.loud($0 + (t - at) / MusicScore.bar) } ?? 0)
        var x = pow(10, db / 20)
        if let r = rise, t < r.upperBound { x *= max(0, (t - r.lowerBound) / (r.upperBound - r.lowerBound)) }
        if let f = fall, t > f.lowerBound { x *= max(0, (f.upperBound - t) / (f.upperBound - f.lowerBound)) }
        if let d = decay, t > d.from { x *= exp((d.from - t) / d.tau) }
        return Float(isTaken ? -x : x)
    }
}

/// The music of a clean-up. The finished piece is never taken apart: what is heard is the piece itself, bar after bar, with its own rises, breaths and drops.
/// The clean-up only decides which way it goes through the piece, so that the light (bar 64) comes when there is really more room.
/// A short clean-up hears a shortened piece. A long one hears it in episodes with silence between them, and each quarter of the work is a drop.
///
/// Bars of the piece: 4 dark, 12 rise, 20 drop, 28 with the whole tune, 36 the lone voice, 44 rise, 48 drop, 56 the last one, 63.5 the question, 64 light.
/// This only decides. `MusicMixer` makes the sound of it.
public struct MusicScore: Sendable {
    /// A bar at 112.5 beats a minute, in seconds.
    public static let rate = 48_000.0, bar = 102_400 / rate
    static let dark = 4, rise = 12, drop = 20, lone = 36, rise2 = 44, drop2 = 48, light = 64, end = 72
    /// Before a bar line this much is left to decide where to go, a seam is this long, more bars than this are not planned, and work shorter than this gets the short light.
    static let early = 0.35, seam = 0.012, whole = 64, short = 14.0

    /// Where the piece may be left (before bar `from`) and entered again (at bar `to`), and how much that is felt. Everything not listed is not done.
    struct Jump { let from: Int, to: Int, cost: Double }
    static let jumps: [Jump] = {
        func on(_ from: [Int], _ to: (Int) -> [Int], _ cost: Double) -> [Jump] { from.flatMap { z in to(z).filter { $0 > z }.map { Jump(from: z, to: $0, cost: cost) } } }
        func list(_ all: [(Int, Int, Double)]) -> [Jump] { all.map { Jump(from: $0, to: $1, cost: $2) } }
        // On through the dark and the first rise.
        var out = list([(6, 8, 1.6), (6, 12, 2.4), (8, 12, 1.2), (8, 16, 2), (10, 12, 2), (10, 16, 3), (10, 18, 3.4), (12, 16, 1.2), (12, 18, 2.6), (14, 16, 1.6), (14, 18, 2), (16, 18, 1.8)])
        // Into the second rise.
        for (a, y, c) in [(1, 44, 3), (1, 45, 3.6), (1, 46, 4.2), (2, 44, 2.6), (2, 45, 3.6), (2, 46, 4), (3, 44, 3.4), (4, 44, 1.8)] { out += list([(4 + a, y, c), (8 + a, y, c)]) }
        out += list([(38, 44, 2.6), (36, 44, 1.6), (40, 44, 2)])
        // After a rise, any drop. The drops stand on the same eight chords.
        out += list([(20, 28, 1), (20, 48, 1), (20, 56, 0.9), (48, 56, 0.8), (48, 28, 1.4)])
        out += on([24, 28, 32, 36, 52, 56], { $0 % 8 == 4 ? [32, 52, 60] : [28, 48, 56] }, 0.9)
        out += on([22, 30, 50], { _ in [30, 50, 58] }, 1.3)
        out += on([22, 26, 30, 34, 50, 54, 58], { _ in [60] }, 2.1) + on([24, 28, 32], { _ in [lone] }, 1.5) + list([(52, lone, 1.5), (60, 63, 1.6), (61, 63, 2.4), (63, 59, 1.4), (62, 59, 2.4)])
        // It takes longer than it seemed.
        return out + list([(36, 28, 1.2), (36, 32, 1.4), (36, 34, 2), (36, 35, 1.6), (64, 48, 1), (64, 56, 1), (64, 60, 2), (64, 59, 2)])
    }()
    /// Straight on, or one of the jumps.
    private static let next: [[Jump]] = (0...light).map { z in ((dark..<light).contains(z) ? [Jump(from: z, to: z, cost: 0)] : []) + jumps.filter { $0.from == z } }
    /// What it costs to go from a bar straight into the light. Only bar 63 was written for it; both rises end on the same chord, so they lead there too.
    private static let out = [64: 0, 48: 1.6, 20: 2.6]
    /// The same for the lone voice, in which a clean-up ends that waits in the Trash.
    private static let toLone = [36: 0, 24: 1.5, 28: 1.5, 32: 1.5, 52: 1.5, 56: 1.5, 20: 4, 48: 4]

    /// Louder in the dark, and a little quieter in the drops, so that nothing is as strong as the light.
    private static let loudness: [(bar: Double, db: Double)] = [(4, 3), (7.5, 3), (8, 1.5), (12, 1.5), (19.4, -0.5), (20, -1.5), (35.99, -1.5), (36, 0), (44, 0), (47.4, -0.5), (48, -1.5), (63.45, -1.5), (63.5, 0), (80, 0)]
    static func loud(_ b: Double) -> Double {
        guard let i = loudness.firstIndex(where: { $0.bar > b }) else { return loudness.last!.db }
        guard i > 0 else { return loudness[0].db }
        let (a, z) = (loudness[i - 1], loudness[i])
        return a.db + (z.db - a.db) * (b - a.bar) / (z.bar - a.bar)
    }

    // MARK: What is known of the work

    /// nil before the first clean-up, then how it ended.
    public private(set) var ending: MusicEnding?
    public private(set) var isWorking = false
    /// A silence between two episodes of a long clean-up.
    public private(set) var isQuiet = false
    public private(set) var voices: [MusicVoice] = []
    /// When the light comes or came.
    public private(set) var light: Double?
    /// The door closes from then to then.
    public private(set) var door: ClosedRange<Double>?
    /// Every bar line and where the music went there. nil is into silence.
    public private(set) var way: [Int?] = []

    private var seed: UInt64, ids = 0
    private var was = 0.0, clock = 0.0, born = 0.0, done = 0.0, mark = 0.0
    private var seen: [(at: Double, done: Double)] = []
    private var isAgain = false, isCalm = false
    private var goal = MusicScore.light, cost: [[(to: Int, cost: Double)]] = [], least: [[Double]] = []
    /// The bar line at which the piece was entered last, the bar that was, and the bar heard now.
    private var at = 0.0, from = 0, bar = 0
    private var heard: Set<Int> = [], drops: [Int] = [], rises: [Int] = [], left = 0
    /// Of the work in bars, as it looks now.
    private var length = 1e6
    private var asked: Double?, breath: Int?, now: Int?

    public init(seed: UInt64 = .random(in: 0..<1_000_000_000)) { self.seed = seed }

    private mutating func chance() -> Double { seed = (seed * 1_664_525 + 1_013_904_223) & 0xffff_ffff; return Double(seed) / 4_294_967_296 }

    // MARK: The way through the piece

    /// `least[n][z]`: the least that has to be put up with to come from bar z to the goal in exactly n bars. A little chance in it, so that one clean-up is not like the other.
    private mutating func chart(_ goal: Int) {
        self.goal = goal
        var cost: [[(to: Int, cost: Double)]] = []
        for l in Self.next { cost.append(l.map { ($0.to, $0.cost == 0 ? 0 : $0.cost + chance() * 1.3) }) }
        var least = [(0...Self.light).map { z in goal == Self.lone ? Self.toLone[z] ?? 9 : Self.out[z] ?? 7 }]
        for n in 1...Self.whole {
            least.append(cost.enumerated().map { z, l in z < Self.dark ? 99 : l.reduce(99) { min($0, $1.cost + (isShut($1.to) ? 99 : least[n - 1][$1.to + 1])) } })
        }
        (self.cost, self.least) = (cost, least)
    }
    /// Bars that would tell of the end before it is there.
    private func isShut(_ y: Int) -> Bool { y >= Self.light || goal == Self.lone && (y >= 63 || y >= Self.lone && y < Self.rise2) }
    /// The next bar, when the piece stands before bar z and the goal should come in n bars.
    private func step(_ z: Int, _ n: Int) -> Int {
        var best = (99.0, z)
        for (y, c) in cost.indices.contains(z) ? cost[z] : [] where !isShut(y) {
            let again = y != z && heard.contains(y) ? 1.2 : 0
            for (k, extra) in [(n, 0), (n + 1, 1.2), (n + 2, 3)] {
                let v = c + again + extra + (least.indices.contains(k - 1) ? least[k - 1][y + 1] : 99)
                if v < best.0 { best = (v, y) }
            }
        }
        return best.1
    }

    // MARK: The clean-up

    /// `aim`: how it is meant to end, in the light or in the Trash. `again`: the Trash is being emptied, which goes on from the lone voice with the second rise.
    /// Work joined halfway, because the app was hidden until then, tells how much is `done`.
    public mutating func start(_ now: Double, done: Double = 0, again: Bool = false, aim: MusicEnding = .free) {
        was = now
        leave(now, 0.15)
        (isWorking, ending, light, door) = (true, nil, nil, nil)
        (born, clock, self.done, mark, seen) = (now, 0, done, done, [(0, done)])
        (heard, drops, rises, left) = ([], [Self.drop, Self.drop2, 28, 56], [Self.rise, Self.rise2, 16], 8)
        (breath, isAgain, isCalm, asked) = (nil, again, false, nil)
        way = []
        chart(aim == .trash ? Self.lone : Self.light)
        enter(now + 0.06, again ? Self.rise2 : chance() < 0.5 ? 4 : 8)
        if !again, done < 0.1 { shot(.opening, now + 0.06, 9) }
    }

    /// Bars until it is done, seen from `ahead` seconds later. Judged by the last stretch and by the whole, for work never goes evenly.
    private mutating func rest(_ ahead: Double) -> Double {
        let first = seen[0], old = seen.first { $0.at > clock - max(3, (clock - first.at) * 0.4) } ?? first
        func rate(_ s: (at: Double, done: Double)) -> Double { (done - s.done) / max(0.05, clock - s.at) }
        let r = clock - first.at < 0.25 ? 0 : 0.5 * rate(first) + 0.5 * rate(clock - old.at > 0.3 ? old : first)
        length = r > 0 ? 1 / r / Self.bar : 1e6
        return (1 - done) * length - ahead / Self.bar
    }

    /// Asked some thirty times a second while there is work.
    public mutating func tick(_ now: Double, done: Double) {
        guard isWorking else { return }
        clock += now - was
        was = now
        self.done = done
        if clock - seen.last!.at > 0.2 { seen.append((clock, done)) }
        voices.removeAll { $0.end < now }
        if isQuiet { return wait(now) }
        swell(now)
        let at = self.at + Double(bar + 1 - from) * Self.bar
        if now < at - (bar == Self.light - 1 ? 0.05 : Self.early) || asked.map({ now < $0 + Self.bar / 2 - 0.05 }) == true { return }
        asked = nil
        // The next bar line is near: where to?
        bar += 1
        let z = bar, rest = rest(at - now), n = max(1, Int((rest + 0.55).rounded(.up))), isNear = length <= Double(Self.whole + 6) || rest < 15
        let to = isNear && n < Self.whole ? step(z, n) : stroll(z)
        way.append(to)
        guard let y = to else { return close(at, z) }
        heard.insert(y)
        if y != z { enter(at, y, leaving: z) }
        if !isNear, y == 3 || left == 1 && y < Self.rise { dim(at) }
        // The last half bar before the light is the question. Bar 63 has it, after the rises it is put there.
        if n == 1, goal == Self.light, y == 19 || y == 47 { asked = at + Self.bar / 2; ask(at + Self.bar / 2) }
    }

    /// A long clean-up: one episode after another, and silence between.
    private mutating func stroll(_ z: Int) -> Int? {
        left -= 1
        if z == Self.dark, from < Self.dark { return nil }
        if z < Self.dark { return z }
        // After the lone voice the ground of the beginning, then nothing.
        if z == Self.lone + 8 { return 2 }
        if z <= Self.rise, z > Self.dark { return left > 0 ? (z == Self.rise ? Self.dark : z) : z % 4 != 0 ? z : nil }
        if z == Self.drop || z == Self.drop2 {
            left = 8
            mark = max(mark, done)
            let y = drops.removeFirst()
            drops.append(y)
            return y
        }
        if z >= Self.drop && z < Self.lone || z > Self.drop2 {
            if left > 0 || z % 4 != 0 { return z == 60 ? 32 : z }
            isCalm.toggle()
            left = 8
            return isCalm ? Self.lone : Self.dark
        }
        return z
    }
    private mutating func close(_ at: Double, _ z: Int) {
        let low = now.flatMap(voice)?.dimmed == nil ? 0 : MusicVoice.dim
        cut(at)
        follow(ring(at, Double(z), low))
        isQuiet = true
    }
    /// In the silence: the next rise begins so that its drop falls on the next quarter of the work, and the last one so that it ends in the light.
    private mutating func wait(_ now: Double) {
        let rest = rest(0), goal = mark + max(0.125, 36 / length), to = rises[0], long = Double((to == Self.rise2 ? Self.drop2 : Self.drop) - to)
        if rest <= 11.6 { wake(now, Self.rise2) } else if goal < 1 - 20 / length, (goal - done) * length <= long {
            rises.append(rises.removeFirst())
            wake(now, to)
        }
    }
    private mutating func wake(_ now: Double, _ y: Int) {
        isQuiet = false
        heard = []
        left = 99
        enter(now + 0.06, y, rise: y == Self.rise ? 0.3 : Self.bar * 0.8)
    }

    // MARK: The sounds

    private func voice(_ id: Int) -> MusicVoice? { voices.first { $0.id == id } }
    private mutating func change(_ id: Int?, _ f: (inout MusicVoice) -> Void) { if let i = voices.firstIndex(where: { $0.id == id }) { f(&voices[i]) } }

    /// From the time `at` the piece goes on from bar y. What was heard until then rings out by itself.
    private mutating func enter(_ at: Double, _ y: Int, leaving z: Int? = nil, rise: Double = seam, level: Double = 0) {
        if let z { release(at, Self.seam); ring(at, Double(z)) }
        (self.at, from, bar) = (at, y, y)
        // The first note is there at full strength, so the piece comes in a moment before it.
        let pre = min(Self.seam, Double(y) * Self.bar), t = max(0, at - pre)
        ids += 1
        var v = MusicVoice(id: ids, sound: .piece, from: Double(y) * Self.bar - pre, start: t, level: level, bar: Double(y), at: at)
        v.rise = t...t + rise
        v.end = at + Double(Self.end - y) * Self.bar
        v.fall = v.end - Self.seam...v.end
        voices.append(v)
        now = ids
    }
    /// Lets the piece go: `secs` before the time `at` it begins to fade, and at that time it is gone.
    private mutating func release(_ at: Double, _ secs: Double) {
        for i in voices.indices where voices[i].bar != nil && !voices[i].isLeft && voices[i].end > at {
            let a = max(at - secs, was, voices[i].start + 0.001), end = max(at, a + 0.004)
            voices[i].fall = a...end
            voices[i].end = end
        }
        now = nil
    }
    /// The piece stays at full strength up to the line and goes over into its own echo there. The file has a little of the piece before each echo, so in the seam they are the same sound twice.
    /// Fading it out before would be heard as a tick.
    private mutating func cut(_ at: Double) {
        for i in voices.indices where voices[i].bar != nil && !voices[i].isLeft && voices[i].end > at { voices[i].fall = at - Self.seam...at; voices[i].end = at }
        now = nil
    }
    /// The echo that takes over from it.
    private mutating func follow(_ id: Int) {
        change(id) { v in
            v = MusicVoice(id: v.id, sound: v.sound, from: -Self.seam, start: v.start - Self.seam, end: v.end, level: v.level, bar: nil, at: v.at)
            v.rise = v.start...v.at
        }
    }
    private mutating func dim(_ at: Double) { change(now) { $0.dimmed = at } }
    @discardableResult
    private mutating func ring(_ at: Double, _ z: Double, _ more: Double = 0) -> Int { shot(.ring(before: z), max(at, was), Self.loud(z - 0.01) + more) }
    @discardableResult
    private mutating func shot(_ s: MusicSound, _ at: Double, _ level: Double, from: Double = 0) -> Int {
        ids += 1
        var v = MusicVoice(id: ids, sound: s, from: from, start: at, level: level, bar: nil, at: at)
        v.end = at + s.length - from
        voices.append(v)
        return ids
    }
    /// The breath before the light: the music stops, the room is pulled away, and one voice asks.
    private mutating func ask(_ at: Double) {
        release(at, 0.04)
        let echo = ring(at, Double(bar) + 0.5, -6)
        change(echo) { $0.decay = (at + 0.02, 0.16) }
        shot(.question, at, 1)
    }
    /// Very short work never reaches a rise of the piece: a breath drawn in, up to the moment it is done.
    private mutating func swell(_ now: Double) {
        guard breath == nil, bar <= 10, now - born >= 0.45 else { return }
        let r = rest(0)
        guard r <= 1.7 else { return }
        let h = half(now + 0.05 + max(0.1, r * Self.bar)), from = max(0, 2 * Self.bar - (h - now - 0.03))
        breath = shot(.breath, now + 0.03, 1, from: from)
        change(breath) { $0.rise = now + 0.03...now + 0.2 }
    }
    /// The next half bar.
    private func half(_ t: Double) -> Double { at + ((t - at) / (Self.bar / 2) - 1e-6).rounded(.up) * Self.bar / 2 }

    // MARK: The end

    public mutating func finish(_ now: Double, _ how: MusicEnding) {
        guard isWorking else { return }
        was = now
        let wasQuiet = isQuiet, secs = now - born, bar = Self.bar
        (isQuiet, isWorking, ending) = (false, false, how)
        switch how {
        case .free:
            // The piece may be about to ask by itself: then it is only waited for.
            let own = self.now != nil && from <= 63 && from > 47 ? at + (63.5 - Double(from)) * bar : nil
            var call: Double
            if let asked, asked + bar / 2 > now + 0.03 { call = asked }
            else if let own, own + bar / 2 > now + 0.05, own - now < bar * 0.8 { call = own }
            else if wasQuiet { call = now + 0.06; shot(.question, call, 1) }
            else { call = half(now + 0.07); ask(call) }
            change(breath) { $0.decay = (call, 0.04) }
            let light = call + bar / 2
            self.light = light
            release(light, Self.seam)
            enter(light, Self.light)
            var end = light + Double(Self.end - Self.light) * bar, more = 0.0
            if !isAgain, secs < Self.short {
                // Short work, short light: its first bar, and then the last three.
                more = 5
                enter(light + bar, 69, leaving: 65, level: more)
                end = light + 4 * bar
            }
            follow(shot(.last, end, more))
        case .trash:
            let at = wasQuiet ? now + 0.06 : self.at + max(0, ((now + 0.07 - self.at) / bar).rounded(.up)) * bar
            enter(at, Self.lone, leaving: wasQuiet ? nil : self.bar + 1)
            cut(at + 8 * bar)
            follow(ring(at + 8 * bar, 44))
        case .nothing, .stopped:
            // The door closes on the music, and behind it three notes in glass.
            let slow = how == .nothing ? bar * 0.75 : bar * 0.5, at = wasQuiet ? now + 0.06 : half(now + slow * 0.8)
            if !wasQuiet {
                door = now...at
                release(at + 0.15, at - now)
                for i in voices.indices where voices[i].bar == nil && voices[i].end > at { voices[i].decay = (max(now, at - 0.3), 0.12) }
            }
            let last = shot(how == .nothing ? .unanswered : .calm, at, how == .nothing ? 4 : 6)
            change(last) { $0.isBehindDoor = false }
        }
    }

    /// Everything out of the way for something new.
    public mutating func leave(_ at: Double, _ slow: Double) {
        was = at
        release(at + slow, slow)
        for i in voices.indices where voices[i].end >= at && !voices[i].isLeft {
            if voices[i].bar == nil { voices[i].decay = (at, slow / 3); voices[i].end = min(voices[i].end, at + slow * 3) }
            voices[i].isLeft = true
        }
        (isQuiet, isWorking, now) = (false, false, nil)
    }

    /// The whole piece from its first bar to the last echo, as it was written.
    public mutating func playAll(_ now: Double) {
        leave(now, 0.15)
        (ending, light, door) = (nil, nil, nil)
        // The file was made to go round: the last echo lies over its first bars too, and there it is taken out again.
        let whole = shot(.piece, now + 0.06, 0)
        let echo = shot(.last, now + 0.06, 0)
        change(echo) { $0.isTaken = true }
        change(whole) { $0.fall = $0.end - Self.seam...$0.end }
        follow(shot(.last, now + 0.06 + Double(Self.end) * Self.bar, 0))
    }

    /// Nothing is heard any more, and nothing is to come.
    public func isOver(_ t: Double) -> Bool { !isWorking && isStill(t) }
    public func isStill(_ t: Double) -> Bool { voices.allSatisfy { $0.end <= t } }
}
