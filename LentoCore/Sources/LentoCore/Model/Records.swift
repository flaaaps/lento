import Foundation

public enum Mood: String, Codable, Sendable, CaseIterable { case calm, content, scattered, restless, tense, low }

public enum CheckInContext: String, Codable, Sendable, CaseIterable, Identifiable {
    case work, study, beforeMeeting, afterWork, beforeSleep, overwhelmed, takingABreak, justBecause
    public var id: String { rawValue }
}

public struct DailyCheckIn: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    /// 1 (calm) to 5 (very stressed). Self-reported, never derived from sensors.
    public var stress: Int?
    public var energy: Int?
    public var mood: Mood?
    public var availableMinutes: Int?
    public var context: CheckInContext?

    public init(id: UUID = UUID(), date: Date, stress: Int? = nil, energy: Int? = nil, mood: Mood? = nil, availableMinutes: Int? = nil, context: CheckInContext? = nil) {
        self.id = id
        self.date = date
        self.stress = stress.map { min(5, max(1, $0)) }
        self.energy = energy.map { min(5, max(1, $0)) }
        self.mood = mood
        self.availableMinutes = availableMinutes
        self.context = context
    }
}

public enum Feeling: String, Codable, Sendable, CaseIterable, Identifiable {
    case calmer, moreFocused, aboutTheSame, moreTense, uncomfortable
    public var id: String { rawValue }
}

public enum PaceComfort: String, Codable, Sendable, CaseIterable { case tooSlow, comfortable, tooFast }
public enum AgainPreference: String, Codable, Sendable, CaseIterable { case yes, maybe, no }

public struct SessionFeedback: Codable, Hashable, Sendable {
    public var feelings: Set<Feeling>
    public var pace: PaceComfort?
    public var again: AgainPreference?
    public var recordedAt: Date

    public init(feelings: Set<Feeling> = [], pace: PaceComfort? = nil, again: AgainPreference? = nil, recordedAt: Date) {
        self.feelings = feelings
        self.pace = pace
        self.again = again
        self.recordedAt = recordedAt
    }

    public var isEmpty: Bool { feelings.isEmpty && pace == nil && again == nil }
}

public enum SessionSource: String, Codable, Sendable { case recommendation, library, quickPause, routine, onboarding, shortcut }
public enum SessionOutcome: String, Codable, Sendable { case completed, endedEarly }

public struct CompletedSession: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var protocolID: String
    public var protocolVersion: Int
    public var paceID: String
    public var plannedSeconds: Int
    public var completedSeconds: Int
    public var startedAt: Date
    public var endedAt: Date
    public var timeZone: String
    public var outcome: SessionOutcome
    public var source: SessionSource
    /// The stress level from a check-in shortly before the session, if there was one.
    public var stressBefore: Int?
    public var feedback: SessionFeedback?

    public init(id: UUID = UUID(), protocolID: String, protocolVersion: Int, paceID: String, plannedSeconds: Int, completedSeconds: Int, startedAt: Date, endedAt: Date, timeZone: String, outcome: SessionOutcome, source: SessionSource, stressBefore: Int? = nil, feedback: SessionFeedback? = nil) {
        self.id = id
        self.protocolID = protocolID
        self.protocolVersion = protocolVersion
        self.paceID = paceID
        self.plannedSeconds = plannedSeconds
        self.completedSeconds = completedSeconds
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.timeZone = timeZone
        self.outcome = outcome
        self.source = source
        self.stressBefore = stressBefore
        self.feedback = feedback
    }

    /// The wall-clock time where the person was, even if they have travelled since.
    public func localTime(fallback calendar: Calendar) -> TimeOfDay {
        var local = calendar
        if let zone = TimeZone(identifier: timeZone) { local.timeZone = zone }
        return TimeOfDay(date: startedAt, calendar: local)
    }
}

/// A recommendation the person asked to replace.
public struct RecommendationDismissal: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var protocolID: String
    public var date: Date

    public init(id: UUID = UUID(), protocolID: String, date: Date) {
        self.id = id
        self.protocolID = protocolID
        self.date = date
    }
}
