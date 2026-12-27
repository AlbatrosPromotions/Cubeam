import AVFAudio
import Foundation
import Testing
@testable import ChinniCore

@Suite struct MusicTests {
    /// One clean-up that is only acted, looked at some thirty times a second as in the app. Work never goes quite evenly.
    private func act(_ secs: Double, _ how: MusicEnding, again: Bool = false, seed: Int = 1) -> (score: MusicScore, end: Double) {
        var m = MusicScore(seed: UInt64(seed * 7919)), k = 0
        m.start(0, again: again, aim: how == .trash ? .trash : .free)
        while true {
            k += 1
            let x = Double(k) / 30 / secs
            if x >= 1 { break }
            m.tick(Double(k) / 30, done: x + 0.035 * sin(x * .pi * 3) * (1 - x))
        }
        m.finish(Double(k) / 30, how)
        return (m, Double(k) / 30)
    }

    @Test(arguments: [2.8, 5, 14, 30, 45, 90, 200, 400]) func lightComesWhenThereIsRoomAndNotBefore(_ secs: Double) throws {
        for seed in 1...8 {
            for again in [false, true] {
                let (m, end) = act(secs, .free, again: again, seed: seed)
                #expect(m.way.allSatisfy { ($0 ?? 0) < MusicScore.light })
                #expect(try #require(m.light) - end < 2.6)
                #expect(m.voices.contains { $0.bar == Double(MusicScore.light) })
                // Short work, short light.
                #expect(m.voices.contains { $0.bar == 69 } == (!again && secs < 14))
                #expect(m.voices.last?.sound == .last)
            }
        }
    }

    @Test(arguments: [9.0, 20, 130]) func whatWaitsInTheTrashEndsWithTheLoneVoice(_ secs: Double) throws {
        for seed in 1...8 {
            let (m, end) = act(secs, .trash, seed: seed), lone = try #require(m.voices.last { $0.sound == .piece })
            #expect(lone.bar == Double(MusicScore.lone) && lone.start - end < 2.6)
            #expect(m.light == nil && !m.voices.contains { $0.sound == .question })
            #expect(m.isOver(lone.start + 11 * MusicScore.bar) && !m.isOver(lone.start + 7 * MusicScore.bar))
        }
    }

    @Test(arguments: [(MusicEnding.stopped, MusicSound.calm), (.nothing, .unanswered)]) func withoutRoomThereIsNoLight(_ how: MusicEnding, _ last: MusicSound) throws {
        for seed in 1...8 {
            let (m, end) = act(40, how, seed: seed), notes = try #require(m.voices.last)
            #expect(m.light == nil && m.door != nil)
            #expect(notes.sound == last && !notes.isBehindDoor && notes.start - end < 2.6)
            // The piece itself is gone by then.
            #expect(m.voices.filter { $0.sound == .piece }.allSatisfy { $0.end <= notes.start + 0.2 })
        }
    }

    @Test func longCleaningHasSilenceInIt() {
        #expect(!act(60, .free).score.way.contains(nil))
        let way = act(400, .free).score.way
        #expect(way.count { $0 == nil } >= 2)
        #expect(way.contains(MusicScore.drop) && way.contains(MusicScore.drop2))
    }

    /// Only the listed ways are gone, each on a bar line, and nothing is cut off without an echo of its own.
    @Test func goesOnlyWhereItIsAllowed() {
        for seed in 1...20 {
            let way = act(75, .free, seed: seed).score.way.compactMap { $0 }
            for (a, b) in zip(way, way.dropFirst()) where b != a + 1 { #expect(MusicScore.jumps.contains { $0.from == a + 1 && $0.to == b }, "\(a + 1) → \(b)") }
        }
    }

    @Test func shareNeverGoesBackAndKnowsTheShortestWork() {
        var quick = MusicShare.cleaning, slow = MusicShare.cleaning
        #expect(quick.at(0, done: 0) == 0)
        // Done at once, and still shown for 2.8 seconds and a moment.
        #expect(abs(quick.at(1.4, done: 1) - 1.4 / 3.45) < 1e-9)
        let all = (1...300).map { slow.at(Double($0) / 10, done: min(1, Double($0) / 250)) }
        #expect(zip(all, all.dropFirst()).allSatisfy { $0 <= $1 } && all.last! == 0.995)
    }

    /// All that is played besides the piece lies in one file, with a step between any two that is never played.
    @Test func soundsLieOneAfterAnother() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/Music").standardizedFileURL
        let all: [MusicSound] = [.question, .opening, .breath, .unanswered, .calm] + MusicSound.rings.indices.map { .ring($0) } + [.last], places = all.map(\.place)
        #expect(zip(places, places.dropFirst()).allSatisfy { $1.from - $0.from - $0.long == MusicSound.step })
        #expect(try AVAudioFile(forReading: root.appending(path: "Cubeam-yol.m4a")).length >= places.last!.from + places.last!.long)
        #expect(try AVAudioFile(forReading: root.appending(path: "Cubeam.m4a")).length >= MusicSound.piece.place.long)
        #expect(MusicSound.ring(before: 21) == .ring(before: 29) && MusicSound.ring(before: 56) == .ring(before: 32) && MusicSound.ring(before: 9) == .ring(before: 8))
    }

    /// Nowhere in a clean-up is there a tick, and nothing is louder than a loudspeaker can be.
    @Test(arguments: [(4.0, MusicEnding.free, false), (45, .free, false), (20, .trash, false), (30, .stopped, false), (30, .nothing, false), (12, .free, true), (200, .free, false)])
    func seamsAreNotHeard(_ secs: Double, _ how: MusicEnding, _ again: Bool) throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/Music").standardizedFileURL
        let mixer = try MusicMixer { root.appending(path: $0 + ".m4a") }, step = MusicMixer.most / 2, page = MusicMixer.buffer(step)
        var m = MusicScore(seed: 7919), frame = 0, all: [Float] = [], isDone = false
        m.start(0, again: again, aim: how == .trash ? .trash : .free)
        while !isDone || !m.isOver(Double(frame) / MusicScore.rate) {
            let t = Double(frame) / MusicScore.rate
            if !isDone { if t >= secs { m.finish(t, how); isDone = true } else { m.tick(t, done: t / secs) } }
            try mixer.fill(page, m, start: frame, frames: step, from: 1, to: 1)
            all += UnsafeBufferPointer(start: page.floatChannelData![0], count: step)
            frame += step
        }
        #expect(all.allSatisfy { abs($0) < 0.95 })
        // Only what is high, around 14 kHz, a millisecond at a time and against what is around it. The hardest beat of the piece stands four times over it.
        let high = stride(from: 0, to: all.count - 54, by: 48).map { i in
            ((i..<i + 48).reduce(Float(0)) { sum, k in
                let (a, b, c) = (all[k] + all[k + 6], all[k + 1] + all[k + 5], all[k + 2] + all[k + 4])
                return sum + pow(a - 2 * b - c + 4 * all[k + 3], 2)
            } / 48).squareRoot()
        }
        // Under this it is some sixty decibels down, and nobody hears it.
        for i in 60..<high.count - 60 where high[i] > 0.012 {
            let near = max(high[i - 60..<i - 4].max()!, high[i + 5..<i + 61].max()!)
            #expect(high[i] < near * 8, "a tick at \(Double(i) / 1000)")
        }
    }
}
