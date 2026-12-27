import Foundation

/// All sounds in lento. are calculated here. There are no recordings and nothing to license.
nonisolated enum SoundSynth {
    static let sampleRate = 44_100.0

    enum Cue: CaseIterable { case inhale, topUp, exhale, attention, end }

    /// A soft, bell-like tone with a slow attack. Starts and ends in silence.
    static func tone(_ cue: Cue) -> [Float] {
        let (frequency, seconds, level): (Double, Double, Double) = switch cue {
        case .inhale: (392.00, 1.8, 0.16)
        case .topUp: (440.00, 0.9, 0.11)
        case .exhale: (293.66, 2.2, 0.16)
        case .attention: (329.63, 2.0, 0.12)
        case .end: (261.63, 3.6, 0.17)
        }
        let count = Int(seconds * sampleRate)
        return (0..<count).map { index in
            let time = Double(index) / sampleRate
            let attack = min(1, time / 0.09)
            let release = min(1, (seconds - time) / 0.25)
            let envelope = attack * attack * (3 - 2 * attack) * exp(-time * 2.1 / seconds) * max(0, release)
            let phase = 2 * .pi * frequency * time
            let body = sin(phase) + 0.22 * sin(phase * 2.002) * exp(-time * 3) + 0.08 * sin(phase * 3.01) * exp(-time * 5)
            return Float(level * envelope * body / 1.3)
        }
    }

    /// Filtered noise that loops without a seam.
    static func ambience(shore: Bool, seconds: Double = 27) -> [Float] {
        let count = Int(seconds * sampleRate)
        let overlap = Int(2 * sampleRate)
        var generator = SeededNoise(seed: shore ? 11 : 7)
        var low = 0.0, lower = 0.0
        let cutoff = shore ? 0.055 : 0.03
        var raw = [Double](repeating: 0, count: count + overlap)
        for index in raw.indices {
            low += cutoff * (generator.next() - low)
            lower += cutoff * (low - lower)
            raw[index] = shore ? low * 0.7 + lower : lower * 1.5
        }
        // Fade the tail into the beginning so the loop point disappears.
        var loop = Array(raw[0..<count])
        for index in 0..<overlap {
            let mix = Double(index) / Double(overlap)
            loop[index] = raw[index] * sqrt(mix) + raw[count + index] * sqrt(1 - mix)
        }
        let waves = shore ? 3.0 : 2.0
        for index in loop.indices {
            let position = Double(index) / Double(count)
            let swell = 0.5 - 0.5 * cos(2 * .pi * waves * position)
            loop[index] *= shore ? 0.25 + 0.75 * swell * swell : 0.75 + 0.25 * swell
        }
        let peak = loop.reduce(0) { max($0, abs($1)) }
        let gain = peak > 0 ? 0.13 / peak : 0
        return loop.map { Float($0 * gain) }
    }

    /// Repeatable noise, so the sound is identical on every launch and in tests.
    struct SeededNoise {
        private var state: UInt64
        init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
        mutating func next() -> Double {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return Double(state >> 11) / Double(1 << 53) * 2 - 1
        }
    }
}
