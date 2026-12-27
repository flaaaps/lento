import Foundation

public enum UserGoal: String, Codable, Sendable, CaseIterable, Identifiable {
    case lessStress, switchOff, eveningRoutine, consciousBreaks, focus, regularPractice, wellbeing
    public var id: String { rawValue }
}

public enum StressFrequency: String, Codable, Sendable, CaseIterable { case rarely, sometimes, often, mostDays }

public struct DailySchedule: Codable, Hashable, Sendable {
    public var wake = TimeOfDay(7)
    public var bed = TimeOfDay(23)
    public var workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    public var workStart = TimeOfDay(9)
    public var workEnd = TimeOfDay(17, 30)
    public var breaks: [TimeOfDay] = []
    public var preferredParts: Set<DayPart> = []
    /// Irregular days: work hours are ignored and sessions may move further from their usual time.
    public var isFlexible = false
    /// False until the person entered their own times. Defaults must not be presented as knowledge.
    public var isConfirmed = false

    public init() {}

    public func isWorkday(_ weekday: Weekday) -> Bool { workdays.contains(weekday) }
}

public struct UserProfile: Codable, Hashable, Sendable {
    public var name = ""
    public var goals: Set<UserGoal> = []
    public var experience: ExperienceLevel = .new
    public var stressFrequency: StressFrequency?
    public var stressfulParts: Set<DayPart> = []
    public var preferredMinutes = 3
    public var dailyMinutes = 10
    public var schedule = DailySchedule()

    public init() {}
}

public enum AmbientSound: String, Codable, Sendable, CaseIterable { case none, air, shore }

public struct GuidancePreferences: Codable, Hashable, Sendable {
    /// Sound is off until someone turns it on, so a first session in an open-plan office stays private.
    public var voice = false
    public var tones = false
    public var ambient: AmbientSound = .none
    public var haptics = true

    public init() {}
    public var usesAudio: Bool { voice || tones || ambient != .none }
}

public enum AppearancePreference: String, Codable, Sendable, CaseIterable { case system, light, dark }

public enum ReminderKind: String, Codable, Sendable, CaseIterable {
    case routine, windDown, beforeMeeting
}

public struct NotificationPreferences: Codable, Hashable, Sendable {
    public var isEnabled = false
    public var kinds: Set<ReminderKind> = [.routine, .windDown]
    public var maxPerDay = 2
    public var quietStart = TimeOfDay(22)
    public var quietEnd = TimeOfDay(7, 30)
    public var pausedUntil: Date?
    public var snoozeMinutes = 15

    public init() {}
}

public struct UserPreferences: Codable, Hashable, Sendable {
    public var guidance = GuidancePreferences()
    public var gentleOnly = false
    public var appearance: AppearancePreference = .system
    public var usesCalendar = false
    /// Calendars that are not read, by the identifier the system gives them. Kept as exclusions so a new calendar counts
    /// until someone says otherwise. Only means something on this device.
    public var excludedCalendars: Set<String> = []
    public var savesMindfulMinutes = false
    public var readsHealth = false
    public var notifications = NotificationPreferences()
    public var acknowledgedSafetyVersion: Int?

    public init() {}
}

public enum DayRule: Codable, Hashable, Sendable {
    case everyDay, workdays, freeDays
    case custom(Set<Weekday>)

    public func includes(_ weekday: Weekday, schedule: DailySchedule) -> Bool {
        switch self {
        case .everyDay: true
        case .workdays: schedule.isWorkday(weekday)
        case .freeDays: !schedule.isWorkday(weekday)
        case .custom(let days): days.contains(weekday)
        }
    }

    private enum CodingKeys: String, CodingKey { case rule, days }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .rule) {
        case "workdays": self = .workdays
        case "freeDays": self = .freeDays
        case "custom": self = .custom(Set(try container.decode([Weekday].self, forKey: .days)))
        default: self = .everyDay
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .everyDay: try container.encode("everyDay", forKey: .rule)
        case .workdays: try container.encode("workdays", forKey: .rule)
        case .freeDays: try container.encode("freeDays", forKey: .rule)
        case .custom(let days):
            try container.encode("custom", forKey: .rule)
            try container.encode(Weekday.allCases.filter(days.contains), forKey: .days)
        }
    }
}

public enum RoutineMoment: String, Codable, Sendable, CaseIterable { case morning, pause, evening }

public struct RoutineSlot: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var moment: RoutineMoment
    public var days: DayRule
    public var time: TimeOfDay
    /// How far the session may move in either direction to fit the day.
    public var flexibilityMinutes: Int
    public var minutes: Int
    /// `nil` lets the recommendation engine choose.
    public var protocolID: String?
    public var isEnabled: Bool

    public init(id: UUID = UUID(), moment: RoutineMoment, days: DayRule, time: TimeOfDay, flexibilityMinutes: Int = 30, minutes: Int = 3, protocolID: String? = nil, isEnabled: Bool = true) {
        self.id = id
        self.moment = moment
        self.days = days
        self.time = time
        self.flexibilityMinutes = flexibilityMinutes
        self.minutes = minutes
        self.protocolID = protocolID
        self.isEnabled = isEnabled
    }
}

public struct UserRoutine: Codable, Hashable, Sendable {
    public var slots: [RoutineSlot] = []
    public init(slots: [RoutineSlot] = []) { self.slots = slots }
}

/// Everything about the person that is not a dated record.
public struct UserDocument: Codable, Hashable, Sendable {
    public var profile = UserProfile()
    public var preferences = UserPreferences()
    public var routine = UserRoutine()
    public var onboardedAt: Date?

    public init() {}
}
