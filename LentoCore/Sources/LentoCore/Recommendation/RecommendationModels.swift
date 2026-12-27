import Foundation

public struct RecommendationContext: Sendable {
    public var now: Date
    public var calendar: Calendar
    public var profile: UserProfile
    public var gentleOnly: Bool
    public var checkIn: DailyCheckIn?
    public var availability: CalendarAvailability?
    public var history: [CompletedSession]
    public var dismissals: [RecommendationDismissal]
    public var health: HealthContext?
    /// Protocols to leave out for this request, for example after "Something else".
    public var excluding: Set<String>

    public init(now: Date, calendar: Calendar, profile: UserProfile, gentleOnly: Bool = false, checkIn: DailyCheckIn? = nil, availability: CalendarAvailability? = nil, history: [CompletedSession] = [], dismissals: [RecommendationDismissal] = [], health: HealthContext? = nil, excluding: Set<String> = []) {
        self.now = now
        self.calendar = calendar
        self.profile = profile
        self.gentleOnly = gentleOnly
        self.checkIn = checkIn
        self.availability = availability
        self.history = history
        self.dismissals = dismissals
        self.health = health
        self.excluding = excluding
    }
}

/// Why something was recommended. Every case maps to something the app actually knows.
public enum RecommendationReason: Hashable, Sendable {
    case beforeCommitment(minutes: Int)
    case context(CheckInContext)
    case highStress
    case shortOnTime(minutes: Int)
    case mood(Mood)
    case afterWork
    case evening
    case morning
    case busyDay
    case lowEnergy
    case shorterNight
    case goal(UserGoal)
    case likedBefore
    case somethingDifferent
    case simpleStart
    case slowerPace
    case lighterPace
    case neutral

    public var key: String {
        switch self {
        case .beforeCommitment: "beforeCommitment"
        case .context: "context"
        case .highStress: "highStress"
        case .shortOnTime: "shortOnTime"
        case .mood: "mood"
        case .afterWork: "afterWork"
        case .evening: "evening"
        case .morning: "morning"
        case .busyDay: "busyDay"
        case .lowEnergy: "lowEnergy"
        case .shorterNight: "shorterNight"
        case .goal: "goal"
        case .likedBefore: "likedBefore"
        case .somethingDifferent: "somethingDifferent"
        case .simpleStart: "simpleStart"
        case .slowerPace: "slowerPace"
        case .lighterPace: "lighterPace"
        case .neutral: "neutral"
        }
    }
}

/// Which kinds of information went into a recommendation.
public enum ContextSignal: String, Hashable, Sendable, CaseIterable {
    case timeOfDay, checkIn, goals, schedule, calendar, history, health
}

public struct SessionRecommendation: Hashable, Sendable {
    public struct Option: Hashable, Sendable, Identifiable {
        public var protocolID: String
        public var paceID: String
        public var minutes: Int
        public var id: String { protocolID }
    }

    public var option: Option
    /// The first reason is the one to show.
    public var reasons: [RecommendationReason]
    public var alternatives: [Option]
    /// The free time this fits into, when the calendar is connected.
    public var window: DateInterval?
    public var signals: Set<ContextSignal>
    public var rulesVersion: Int
    public var safetyVersion: Int
    /// Scores per protocol, for tests and debugging.
    public var scores: [String: Double]
}
