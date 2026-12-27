import Foundation

public enum InsightRange: String, CaseIterable, Sendable, Identifiable {
    case week, month, all
    public var id: String { rawValue }
}

/// Descriptions of what happened. None of them claims that lento. caused anything.
public enum PersonalInsight: Hashable, Sendable {
    case favouriteTime(DayPart, share: Double)
    case usualLength(minutes: Int)
    case comfortableTechnique(protocolID: String, comfortable: Int, rated: Int)
    case mostlyWeekdays
    case mostlyWeekends
}

public struct InsightSummary: Sendable {
    public struct DayValue: Hashable, Sendable, Identifiable {
        public var day: Date
        public var value: Double
        public var id: Date { day }
    }

    public struct TechniqueShare: Hashable, Sendable, Identifiable {
        public var protocolID: String
        public var sessions: Int
        public var minutes: Int
        public var id: String { protocolID }
    }

    public var interval: DateInterval
    public var sessionCount: Int
    public var minutes: Int
    public var activeDays: Int
    /// One entry per day with practice, or per month in the long view.
    public var practice: [DayValue]
    public var usesMonths: Bool
    public var techniques: [TechniqueShare]
    public var dayParts: [DayPart: Int]
    /// Average self-reported stress per day. Days without a check-in are missing, not zero.
    public var stress: [DayValue]
    public var feelings: [Feeling: Int]
    /// Feelings after sessions that began with a stress level of four or five.
    public var feelingsAfterStress: [Feeling: Int]
    public var ratedAfterStress: Int
    public var insights: [PersonalInsight]
}

public struct InsightEngine: Sendable {
    /// Below these counts a pattern is more likely chance than habit.
    public static let minimumSessions = 8
    public static let minimumRatings = 5
    public static let minimumStressDays = 4

    public init() {}

    public func interval(for range: InsightRange, now: Date, history: [CompletedSession], checkIns: [DailyCheckIn], calendar: Calendar) -> DateInterval {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let start: Date
        switch range {
        case .week: start = calendar.date(byAdding: .day, value: -7, to: tomorrow) ?? now
        case .month: start = calendar.date(byAdding: .day, value: -30, to: tomorrow) ?? now
        case .all:
            let first = (history.map(\.startedAt) + checkIns.map(\.date)).min() ?? now
            start = calendar.startOfDay(for: min(first, calendar.date(byAdding: .day, value: -30, to: tomorrow) ?? now))
        }
        return DateInterval(start: min(start, tomorrow), end: tomorrow)
    }

    public func summary(range: InsightRange, now: Date, history: [CompletedSession], checkIns: [DailyCheckIn], calendar: Calendar) -> InsightSummary {
        let interval = interval(for: range, now: now, history: history, checkIns: checkIns, calendar: calendar)
        // A few seconds by accident are not a session.
        let sessions = history.filter { interval.contains($0.startedAt) && $0.startedAt < interval.end && $0.completedSeconds >= 20 }
        let usesMonths = range == .all && interval.duration > 100 * 86_400
        let unit: Calendar.Component = usesMonths ? .month : .day

        let practice = Dictionary(grouping: sessions) { calendar.dateInterval(of: unit, for: $0.startedAt)?.start ?? $0.startedAt }
            .map { InsightSummary.DayValue(day: $0.key, value: Double($0.value.reduce(0) { $0 + $1.completedSeconds }) / 60) }
            .sorted { $0.day < $1.day }

        let techniques = Dictionary(grouping: sessions, by: \.protocolID)
            .map { InsightSummary.TechniqueShare(protocolID: $0.key, sessions: $0.value.count, minutes: Self.minutes($0.value)) }
            .sorted { ($1.sessions, $0.protocolID) < ($0.sessions, $1.protocolID) }

        let stress = Dictionary(grouping: checkIns.filter { interval.contains($0.date) && $0.stress != nil }) { calendar.startOfDay(for: $0.date) }
            .map { day, entries in
                InsightSummary.DayValue(day: day, value: Double(entries.compactMap(\.stress).reduce(0, +)) / Double(entries.count))
            }
            .sorted { $0.day < $1.day }

        let stressed = sessions.filter { ($0.stressBefore ?? 0) >= 4 && !($0.feedback?.feelings.isEmpty ?? true) }
        return InsightSummary(
            interval: interval, sessionCount: sessions.count, minutes: Self.minutes(sessions),
            activeDays: Set(sessions.map { calendar.startOfDay(for: $0.startedAt) }).count,
            practice: practice, usesMonths: usesMonths, techniques: techniques,
            dayParts: Dictionary(grouping: sessions) { DayPart($0.localTime(fallback: calendar)) }.mapValues(\.count),
            stress: stress, feelings: Self.count(sessions), feelingsAfterStress: Self.count(stressed), ratedAfterStress: stressed.count,
            insights: insights(sessions: sessions, calendar: calendar)
        )
    }

    func insights(sessions: [CompletedSession], calendar: Calendar) -> [PersonalInsight] {
        guard sessions.count >= Self.minimumSessions else { return [] }
        var result: [PersonalInsight] = []
        let total = Double(sessions.count)

        let parts = Dictionary(grouping: sessions) { DayPart($0.localTime(fallback: calendar)) }.mapValues(\.count)
        if let top = parts.max(by: { ($0.value, $1.key.rawValue) < ($1.value, $0.key.rawValue) }), Double(top.value) / total >= 0.5 {
            result.append(.favouriteTime(top.key, share: Double(top.value) / total))
        }

        let completed = sessions.filter { $0.outcome == .completed }
        let lengths = Dictionary(grouping: completed) { max(1, Int((Double($0.plannedSeconds) / 60).rounded())) }.mapValues(\.count)
        if completed.count >= Self.minimumSessions, let top = lengths.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), Double(top.value) / Double(completed.count) >= 0.5 {
            result.append(.usualLength(minutes: top.key))
        }

        if let technique = comfortableTechnique(sessions) { result.append(technique) }

        let weekend = sessions.filter { calendar.isDateInWeekend($0.startedAt) }.count
        if weekend == 0, sessions.count >= 10 { result.append(.mostlyWeekdays) }
        if Double(weekend) / total >= 0.7 { result.append(.mostlyWeekends) }
        return result
    }

    /// "More often" needs something to compare with, so at least two techniques must have enough ratings.
    private func comfortableTechnique(_ sessions: [CompletedSession]) -> PersonalInsight? {
        struct Rating { var id: String; var comfortable: Int; var rated: Int; var share: Double { Double(comfortable) / Double(rated) } }
        let grouped = Dictionary(grouping: sessions.filter { $0.feedback?.pace != nil }, by: \.protocolID)
        var ratings: [Rating] = []
        for (id, items) in grouped where items.count >= Self.minimumRatings {
            ratings.append(Rating(id: id, comfortable: items.filter { $0.feedback?.pace == .comfortable }.count, rated: items.count))
        }
        ratings.sort { $0.share == $1.share ? $0.id < $1.id : $0.share > $1.share }
        guard ratings.count >= 2, ratings[0].share >= 0.7, ratings[0].share - ratings[1].share >= 0.15 else { return nil }
        return .comfortableTechnique(protocolID: ratings[0].id, comfortable: ratings[0].comfortable, rated: ratings[0].rated)
    }

    private static func minutes(_ sessions: [CompletedSession]) -> Int {
        Int((Double(sessions.reduce(0) { $0 + $1.completedSeconds }) / 60).rounded())
    }

    private static func count(_ sessions: [CompletedSession]) -> [Feeling: Int] {
        sessions.reduce(into: [:]) { result, session in
            for feeling in session.feedback?.feelings ?? [] { result[feeling, default: 0] += 1 }
        }
    }
}
