import Foundation

/// The single, versioned place where safety limits are defined. Loaded from `safety-policy.json`.
public struct SafetyPolicy: Codable, Hashable, Sendable {
    public struct Limits: Codable, Hashable, Sendable {
        public var minBreathsPerMinute: Double
        public var maxBreathsPerMinute: Double
        public var minInhaleSeconds: Double
        public var maxInhaleSeconds: Double
        public var maxExhaleSeconds: Double
        public var maxHoldSeconds: Double
        public var maxExhaleToInhaleRatio: Double
        public var maxSessionMinutes: Int
        public var uncomfortableCooldownDays: Int
        public var gentleOnlyMinBreathsPerMinute: Double
    }

    public struct Texts: Codable, Hashable, Sendable {
        public var principle: LocalizedText
        public var notDuring: [LocalizedText]
        public var stopWhen: [LocalizedText]
        public var stopAdvice: LocalizedText
        public var consult: LocalizedText
        public var emergency: LocalizedText
        public var notMedical: LocalizedText
    }

    public struct RestrictionText: Codable, Hashable, Sendable {
        public var id: SafetyRestriction
        public var text: LocalizedText
    }

    public var schemaVersion: Int
    public var policyVersion: Int
    public var reviewStatus: ReviewStatus
    public var lastReviewed: String
    public var minimumReviewStatus: ReviewStatus
    public var publicReleaseReviewStatus: ReviewStatus
    public var limits: Limits
    public var texts: Texts
    public var restrictions: [RestrictionText]
}

public enum SafetyViolation: Hashable, Sendable {
    case notReviewed
    case tooSlow
    case tooFast
    case inhaleOutOfRange
    case exhaleTooLong
    case ratioTooSteep
    case holdTooLong
    case sessionTooLong
    case durationNotReleased
    case excludedByGentleMode
    case recentlyUncomfortable
}

/// What the person told us that limits which sessions may be offered.
public struct PersonalLimits: Hashable, Sendable {
    public var gentleOnly: Bool
    public var uncomfortable: [String: Date]
    public var now: Date

    public init(gentleOnly: Bool = false, uncomfortable: [String: Date] = [:], now: Date) {
        self.gentleOnly = gentleOnly
        self.uncomfortable = uncomfortable
        self.now = now
    }
}

extension SafetyPolicy {
    /// Limits that apply to a pace for everyone, no matter what.
    public func violations(pace: BreathPace) -> Set<SafetyViolation> {
        var found: Set<SafetyViolation> = []
        if pace.seconds(of: [.hold]) > limits.maxHoldSeconds { found.insert(.holdTooLong) }
        guard let rate = pace.breathsPerMinute else { return found }
        if rate < limits.minBreathsPerMinute { found.insert(.tooSlow) }
        if rate > limits.maxBreathsPerMinute { found.insert(.tooFast) }
        let inhale = pace.seconds(of: [.inhale, .topUp])
        let exhale = pace.seconds(of: [.exhale])
        if inhale < limits.minInhaleSeconds || inhale > limits.maxInhaleSeconds { found.insert(.inhaleOutOfRange) }
        if exhale > limits.maxExhaleSeconds { found.insert(.exhaleTooLong) }
        if inhale > 0, exhale / inhale > limits.maxExhaleToInhaleRatio { found.insert(.ratioTooSteep) }
        return found
    }

    /// Limits for one concrete session: content, duration and personal settings together.
    public func violations(protocol item: BreathworkProtocol, pace: BreathPace, minutes: Int, personal: PersonalLimits? = nil) -> Set<SafetyViolation> {
        var found = violations(pace: pace)
        if item.review.status < minimumReviewStatus { found.insert(.notReviewed) }
        if minutes > limits.maxSessionMinutes { found.insert(.sessionTooLong) }
        if !item.durations.allows(minutes) { found.insert(.durationNotReleased) }
        if let personal {
            if personal.gentleOnly, !isAllowedInGentleMode(item, pace: pace) { found.insert(.excludedByGentleMode) }
            if isCoolingDown(item.id, personal: personal) { found.insert(.recentlyUncomfortable) }
        }
        return found
    }

    /// Whether someone may start this session themselves. A technique in its cooldown stays available in the
    /// library, because choosing it again is the person's call. Recommending it is not ours.
    public func allowsManualStart(protocol item: BreathworkProtocol, pace: BreathPace, minutes: Int, personal: PersonalLimits) -> Bool {
        violations(protocol: item, pace: pace, minutes: minutes, personal: personal).subtracting([.recentlyUncomfortable]).isEmpty
    }

    public func isAllowedInGentleMode(_ item: BreathworkProtocol, pace: BreathPace) -> Bool {
        if item.restrictions.contains(.notWhenGentle) || !pace.gentle { return false }
        guard let rate = pace.breathsPerMinute else { return true }
        return rate >= limits.gentleOnlyMinBreathsPerMinute
    }

    public func isCoolingDown(_ protocolID: String, personal: PersonalLimits) -> Bool {
        guard let date = personal.uncomfortable[protocolID] else { return false }
        return personal.now.timeIntervalSince(date) < Double(limits.uncomfortableCooldownDays) * 86_400
    }

    /// The paces someone can choose from right now.
    public func availablePaces(for item: BreathworkProtocol, gentleOnly: Bool) -> [BreathPace] {
        item.paces.filter { pace in
            violations(pace: pace).isEmpty && (!gentleOnly || isAllowedInGentleMode(item, pace: pace))
        }
    }

    public func text(for restriction: SafetyRestriction) -> LocalizedText? {
        restrictions.first { $0.id == restriction }?.text
    }
}
