import Foundation

/// A wall-clock time without a date. Serialised as "HH:mm" so every platform reads it the same way.
public struct TimeOfDay: Hashable, Comparable, Sendable {
    public let minutes: Int

    public init(minutes: Int) {
        let day = 24 * 60
        self.minutes = ((minutes % day) + day) % day
    }

    public init(_ hour: Int, _ minute: Int = 0) {
        self.init(minutes: hour * 60 + minute)
    }

    public init(date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        self.init(parts.hour ?? 0, parts.minute ?? 0)
    }

    public var hour: Int { minutes / 60 }
    public var minute: Int { minutes % 60 }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.minutes < rhs.minutes }

    public func adding(minutes delta: Int) -> TimeOfDay { TimeOfDay(minutes: minutes + delta) }

    /// Minutes from `self` forward to `other`, crossing midnight when needed.
    public func minutes(until other: TimeOfDay) -> Int {
        let difference = other.minutes - minutes
        return difference >= 0 ? difference : difference + 24 * 60
    }

    /// Whether this time lies in the half-open range from `start` to `end`, which may cross midnight.
    public func isWithin(_ start: TimeOfDay, _ end: TimeOfDay) -> Bool {
        if start == end { return false }
        return start < end ? (self >= start && self < end) : (self >= start || self < end)
    }

    /// The moment this time occurs on the given day. Times skipped by a DST change move to the next valid moment.
    public func date(on day: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: day)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: start, matchingPolicy: .nextTime) ?? start.addingTimeInterval(Double(minutes) * 60)
    }
}

extension TimeOfDay: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        let parts = raw.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected HH:mm")
        }
        self.init(parts[0], parts[1])
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        let text = (hour < 10 ? "0" : "") + "\(hour):" + (minute < 10 ? "0" : "") + "\(minute)"
        try container.encode(text)
    }
}

public enum Weekday: String, Codable, Sendable, CaseIterable, Hashable {
    case monday, tuesday, wednesday, thursday, friday, saturday, sunday

    /// Foundation's numbering, where Sunday is 1.
    public var calendarIndex: Int {
        switch self {
        case .sunday: 1
        case .monday: 2
        case .tuesday: 3
        case .wednesday: 4
        case .thursday: 5
        case .friday: 6
        case .saturday: 7
        }
    }

    public init(date: Date, calendar: Calendar) {
        let index = calendar.component(.weekday, from: date)
        self = Weekday.allCases.first { $0.calendarIndex == index } ?? .monday
    }

    /// Weekdays starting with the locale's first day of the week.
    public static func ordered(calendar: Calendar) -> [Weekday] {
        let sorted = allCases.sorted { $0.calendarIndex < $1.calendarIndex }
        let offset = calendar.firstWeekday - 1
        return Array(sorted[offset...] + sorted[..<offset])
    }
}

public enum DayPart: String, Codable, Sendable, CaseIterable, Hashable {
    case morning, midday, afternoon, evening, night

    public init(_ time: TimeOfDay) {
        switch time.hour {
        case 5..<11: self = .morning
        case 11..<14: self = .midday
        case 14..<18: self = .afternoon
        case 18..<23: self = .evening
        default: self = .night
        }
    }
}
