import Foundation

public enum InterruptionReason: String, Codable, Sendable { case leftApp, audio }

public enum SessionState: Hashable, Sendable {
    case idle, preparing, running, paused
    case interrupted(InterruptionReason)
    case completed, cancelled

    public var isFinished: Bool { self == .completed || self == .cancelled }
    public var isActive: Bool { self == .preparing || self == .running }
    public var isWaiting: Bool {
        switch self {
        case .paused, .interrupted: true
        default: false
        }
    }
}

public enum SessionEvent: Hashable, Sendable {
    case began
    case phaseStarted(BreathworkPhase)
    case completed
}

/// The session state machine.
///
/// It never reads a clock. Callers pass the time of a monotonic clock, which makes every transition reproducible
/// in tests and keeps the animation from becoming the source of truth. Elapsed time is always computed from one
/// anchor instead of adding up ticks, so there is nothing that could drift.
public struct SessionEngine: Sendable {
    public static let leadIn = 4.0
    public static let resumeLeadIn = 2.5

    public let timeline: SessionTimeline
    public private(set) var state: SessionState = .idle
    /// Seconds of the session that were actually breathed. A breath repeated after a pause counts once.
    public private(set) var practisedSeconds = 0.0

    /// Monotonic time at which breathing time was, or will be, zero.
    private var anchor = 0.0
    /// Breathing time to return to while not running.
    private var held = 0.0
    private var countedUntil = 0.0
    private var lastPhase: Int?

    public init(timeline: SessionTimeline) { self.timeline = timeline }

    // MARK: Transitions. Each returns whether it was valid in the current state.

    @discardableResult
    public mutating func start(at now: Double, leadIn: Double = SessionEngine.leadIn) -> Bool {
        guard state == .idle else { return false }
        anchor = now + leadIn
        state = .preparing
        return true
    }

    @discardableResult
    public mutating func pause(at now: Double) -> Bool { stop(at: now, into: .paused) }

    @discardableResult
    public mutating func interrupt(_ reason: InterruptionReason, at now: Double) -> Bool { stop(at: now, into: .interrupted(reason)) }

    /// Picks up at the beginning of the breath that was cut off, after a short moment to settle.
    @discardableResult
    public mutating func resume(at now: Double) -> Bool {
        guard state.isWaiting else { return false }
        anchor = now + Self.resumeLeadIn - held
        lastPhase = nil
        state = .preparing
        return true
    }

    @discardableResult
    public mutating func cancel(at now: Double) -> Bool {
        guard !state.isFinished else { return false }
        if state == .running { count(until: now - anchor) }
        held = countedUntil
        state = .cancelled
        return true
    }

    /// Advances the machine. Call as often as you like, at any interval.
    public mutating func tick(at now: Double) -> [SessionEvent] {
        guard state.isActive else { return [] }
        var events: [SessionEvent] = []
        let elapsed = now - anchor
        if state == .preparing {
            guard elapsed >= held else { return [] }
            state = .running
            events.append(.began)
        }
        count(until: elapsed)
        let position = timeline.position(at: elapsed)
        if position.isComplete {
            held = timeline.totalSeconds
            state = .completed
            events.append(.completed)
            return events
        }
        // After a long gap only the current phase is announced, never a backlog of old cues.
        let phase = position.cycle * timeline.phases.count + position.phaseIndex
        if phase != lastPhase {
            lastPhase = phase
            events.append(.phaseStarted(position.phase))
        }
        return events
    }

    // MARK: Reading

    /// Breathing time at `now`, clamped to the session.
    public func elapsed(at now: Double) -> Double {
        state == .running ? min(max(0, now - anchor), timeline.totalSeconds) : held
    }

    public func remaining(at now: Double) -> Double { max(0, timeline.totalSeconds - elapsed(at: now)) }

    /// Seconds until breathing starts while preparing.
    public func leadInRemaining(at now: Double) -> Double {
        state == .preparing ? max(0, anchor + held - now) : 0
    }

    // MARK: Private

    private mutating func stop(at now: Double, into next: SessionState) -> Bool {
        guard state.isActive else {
            // An interruption during a manual pause changes nothing, the person already stopped.
            return false
        }
        if state == .running {
            let elapsed = min(now - anchor, timeline.totalSeconds)
            count(until: elapsed)
            held = timeline.isPaced ? timeline.cycleStart(at: elapsed) : max(0, elapsed)
        }
        state = next
        return true
    }

    private mutating func count(until elapsed: Double) {
        let limit = min(max(0, elapsed), timeline.totalSeconds)
        guard limit > countedUntil else { return }
        practisedSeconds += limit - countedUntil
        countedUntil = limit
    }
}
