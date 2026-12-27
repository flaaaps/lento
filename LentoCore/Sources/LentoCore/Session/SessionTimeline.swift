import Foundation

/// Pure timing. Given a pace and a length, it answers what should happen at any moment.
///
/// Paced sessions always end after a full breath, so nobody is cut off halfway through an exhale.
public struct SessionTimeline: Hashable, Sendable {
    public struct Position: Hashable, Sendable {
        public var cycle: Int
        public var phaseIndex: Int
        public var phase: BreathworkPhase
        public var phaseElapsed: Double
        public var isComplete: Bool

        public var phaseProgress: Double { min(1, max(0, phaseElapsed / phase.seconds)) }
        public var phaseRemaining: Double { max(0, phase.seconds - phaseElapsed) }
    }

    public let phases: [BreathworkPhase]
    public let cycleSeconds: Double
    public let totalSeconds: Double
    private let starts: [Double]

    public init(pace: BreathPace, minutes: Int) { self.init(pace: pace, targetSeconds: Double(minutes) * 60) }

    public init(pace: BreathPace, targetSeconds: Double) {
        precondition(!pace.phases.isEmpty && pace.cycleSeconds > 0, "Validated content always has phases")
        phases = pace.phases
        cycleSeconds = pace.cycleSeconds
        var offset = 0.0
        starts = pace.phases.map { phase in
            defer { offset += phase.seconds }
            return offset
        }
        if pace.phases.contains(where: { $0.kind == .inhale }) {
            totalSeconds = max(1, (targetSeconds / pace.cycleSeconds).rounded()) * pace.cycleSeconds
        } else {
            totalSeconds = targetSeconds
        }
    }

    public var isPaced: Bool { phases.contains { $0.kind == .inhale } }

    public func position(at elapsed: Double) -> Position {
        let clamped = min(max(0, elapsed), totalSeconds)
        let complete = elapsed >= totalSeconds
        // The very end belongs to the last breath, not to one that will never happen.
        let inside = complete ? max(0, totalSeconds - 0.000_001) : clamped
        let cycle = Int(inside / cycleSeconds)
        let withinCycle = inside - Double(cycle) * cycleSeconds
        let index = starts.lastIndex { $0 <= withinCycle } ?? 0
        return Position(cycle: cycle, phaseIndex: index, phase: phases[index], phaseElapsed: withinCycle - starts[index], isComplete: complete)
    }

    /// Start of the breath that contains `elapsed`.
    public func cycleStart(at elapsed: Double) -> Double { Double(position(at: elapsed).cycle) * cycleSeconds }

    /// How full the breath is, from 0 to 1. Drives visuals and haptics, and is itself driven only by time.
    public func breathLevel(at elapsed: Double) -> Double {
        guard isPaced else { return 0.5 }
        guard elapsed > 0, elapsed < totalSeconds else { return 0 }
        let position = position(at: elapsed)
        let hasTopUp = phases.contains { $0.kind == .topUp }
        let firstPeak = hasTopUp ? 0.82 : 1.0
        let eased = Self.ease(position.phaseProgress)
        switch position.phase.kind {
        case .inhale: return firstPeak * eased
        case .topUp: return firstPeak + (1 - firstPeak) * eased
        case .exhale: return 1 - eased
        case .hold: return phases[..<position.phaseIndex].contains { $0.kind == .exhale } ? 0 : 1
        case .open: return 0.5
        }
    }

    /// Soft at both ends, like a breath turning around.
    static func ease(_ progress: Double) -> Double { 0.5 - 0.5 * cos(.pi * min(1, max(0, progress))) }
}
