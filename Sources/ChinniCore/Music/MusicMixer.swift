import Accelerate
import AVFAudio
import Foundation

/// Makes the sound of a `MusicScore`, a stretch at a time. Everything is read from its file while it is heard: as a whole the music would take more than a hundred megabytes of memory.
public final class MusicMixer {
    public static let format = AVAudioFormat(standardFormatWithSampleRate: MusicScore.rate, channels: 2)!
    public static func buffer(_ frames: Int) -> AVAudioPCMBuffer { AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))! }
    /// The most that is made at once, and how often the loudness of a voice is looked at.
    public static let most = 3200
    private static let grain = 64
    /// Room above the peaks: the piece is finished already, but an echo may lie over it. The light is as loud as it was before 0.18.
    private static let volume = Float(pow(10, -4.0 / 20))

    private let urls: [String: URL]
    /// One for each voice, and those that wait for the next.
    private var open: [Int: (name: String, file: AVAudioFile)] = [:], idle: [String: [AVAudioFile]] = [:]
    private let page = MusicMixer.buffer(most), behind = MusicMixer.buffer(most), before = MusicMixer.buffer(most)
    private var door = Door()

    public init(_ find: (String) -> URL?) throws {
        var urls: [String: URL] = [:]
        for name in MusicSound.files {
            guard let url = find(name) else { throw CocoaError(.fileNoSuchFile) }
            let file = try AVAudioFile(forReading: url)
            guard file.processingFormat == Self.format else { throw CocoaError(.fileReadCorruptFile) }
            (urls[name], idle[name]) = (url, [file])
        }
        self.urls = urls
    }

    /// The frames from `start` on, counted by the clock of the music, with the loudness going from `from` to `to`.
    public func fill(_ out: AVAudioPCMBuffer, at offset: Int = 0, _ score: MusicScore, start: Int, frames: Int, from: Float, to: Float) throws {
        let sides = [behind, before]
        for b in sides { for c in 0..<2 { vDSP_vclr(b.floatChannelData![c], 1, vDSP_Length(frames)) } }
        for v in score.voices { try add(v, to: v.isBehindDoor ? behind : before, start, frames) }
        for id in open.keys where !score.voices.contains(where: { $0.id == id && Int($0.end * MusicScore.rate) > start }) { close(id) }
        door.pass(behind, frames, start, score.door)
        for c in 0..<2 {
            let o = out.floatChannelData![c] + offset
            vDSP_vadd(behind.floatChannelData![c], 1, before.floatChannelData![c], 1, o, 1, vDSP_Length(frames))
            var a = from * Self.volume, step = (to - from) * Self.volume / Float(frames)
            vDSP_vrampmul(o, 1, &a, &step, o, 1, vDSP_Length(frames))
        }
        out.frameLength = AVAudioFrameCount(offset + frames)
    }

    private func add(_ v: MusicVoice, to bus: AVAudioPCMBuffer, _ start: Int, _ frames: Int) throws {
        let rate = MusicScore.rate, first = Int((v.start * rate).rounded()), a = max(start, first), z = min(start + frames, v.end.isFinite ? Int((v.end * rate).rounded()) : .max)
        guard a < z else { return }
        let file = try open[v.id]?.file ?? take(v)
        let at = AVAudioFramePosition(v.sound.place.from + Int((v.from * rate).rounded()) + a - first)
        guard at < file.length else { return }
        if file.framePosition != at { file.framePosition = at }
        try file.read(into: page, frameCount: AVAudioFrameCount(z - a))
        let there = Int(page.frameLength)
        var n = 0
        while n < there {
            let long = min(Self.grain, there - n), t = Double(a + n) / rate, x = v.gain(t), y = v.gain(min(t + Double(long) / rate, v.end - 1e-6))
            for c in 0..<2 {
                var x = x, step = (y - x) / Float(long)
                vDSP_vrampmuladd(page.floatChannelData![c] + n, 1, &x, &step, bus.floatChannelData![c] + (a - start) + n, 1, vDSP_Length(long))
            }
            n += long
        }
    }
    private func take(_ v: MusicVoice) throws -> AVAudioFile {
        let name = v.sound.place.file, file = try idle[name]?.popLast() ?? AVAudioFile(forReading: urls[name]!)
        open[v.id] = (name, file)
        return file
    }
    private func close(_ id: Int) {
        guard let (name, file) = open.removeValue(forKey: id) else { return }
        idle[name, default: []].append(file)
    }

    /// What is heard when a door closes on a room: ever less of the high notes, and at last hardly anything.
    private struct Door {
        private static let wide = 12_000.0, shut = 140.0, seam = 480.0
        private var x = [[Float]](repeating: [0, 0], count: 2), y = [[Float]](repeating: [0, 0], count: 2), isClosing = false
        mutating func pass(_ b: AVAudioPCMBuffer, _ frames: Int, _ start: Int, _ time: ClosedRange<Double>?) {
            guard let time else { if isClosing { self = Door() }; return }
            isClosing = true
            let rate = MusicScore.rate, from = Int((time.lowerBound * rate).rounded()), long = max(0.01, time.upperBound - time.lowerBound), grain = 32
            for n in stride(from: max(0, from - start), to: frames, by: grain) {
                let way = min(1, Double(start + n - from) / rate / long), w = 2 * Double.pi * Self.wide * pow(Self.shut / Self.wide, way) / rate
                let alpha = sin(w) / (2 * pow(10, 0.3 / 20)), a0 = 1 + alpha, b1 = Float((1 - cos(w)) / a0), b0 = b1 / 2, a1 = Float(-2 * cos(w) / a0), a2 = Float((1 - alpha) / a0)
                for c in 0..<2 {
                    let d = b.floatChannelData![c]
                    for i in n..<min(n + grain, frames) {
                        let dry = d[i], wet = b0 * dry + b1 * x[c][0] + b0 * x[c][1] - a1 * y[c][0] - a2 * y[c][1]
                        (x[c][1], x[c][0], y[c][1], y[c][0]) = (x[c][0], dry, y[c][0], wet)
                        // The filter has to hear a little before it is trusted.
                        let trust = min(1, Float(Double(start + i - from) / Self.seam))
                        d[i] = dry + (wet - dry) * trust
                    }
                }
            }
        }
    }
}

/// How much of the work is over, counted in time and not in bytes: the music has to know when it ends.
public struct MusicShare: Sendable {
    /// The work is shown for that long at least, and after the last thing the app looks at the room for so long.
    private let least: Double, tail: Double
    private var over: Double?
    private init(least: Double, tail: Double) { (self.least, self.tail) = (least, tail) }
    public static let cleaning = MusicShare(least: 2.8, tail: 0.65), erasing = MusicShare(least: 0, tail: 0.6)

    public mutating func at(_ seconds: Double, done: Double) -> Double {
        guard done > 0, seconds > 0 else { return 0 }
        if done >= 1, over == nil { over = seconds }
        return min(0.995, seconds / (max(least, over ?? seconds / done) + tail))
    }
}
