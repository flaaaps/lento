#if DEBUG
import LentoCore
import SwiftUI

/// Invented data for tests, previews and screenshots. Not part of release builds.
enum SampleData {
    static func fill(_ store: any LentoStore, now: Date, withHistory: Bool) throws {
        var document = UserDocument()
        document.onboardedAt = now.addingTimeInterval(-40 * 86_400)
        document.preferences.acknowledgedSafetyVersion = 1
        document.profile.experience = .some
        document.profile.goals = [.lessStress, .switchOff]
        document.profile.schedule.isConfirmed = true
        document.routine = RoutineSuggester.suggest(for: document.profile)
        try store.save(document)
        guard withHistory else { return }

        let calendar = Calendar.current
        let techniques = ["long-exhale", "long-exhale", "belly-breath", "even-breath", "long-exhale", "small-pause"]
        for index in 0..<26 {
            guard let day = calendar.date(byAdding: .day, value: -(index * 4 / 3) - 1, to: now) else { continue }
            let time = index % 4 == 1 ? TimeOfDay(12, 40) : TimeOfDay(21, 10 + index % 5 * 7)
            let start = time.date(on: day, calendar: calendar)
            let minutes = [3, 5, 5, 2, 3][index % 5]
            let stress = [4, 3, 5, 2, 4, 3, 4][index % 7]
            let feelings: Set<Feeling> = [[.calmer], [.aboutTheSame], [.calmer], [], [.calmer, .moreFocused], [.moreTense]][index % 6]
            try store.save(DailyCheckIn(date: start.addingTimeInterval(-300), stress: stress, energy: 1 + index % 4))
            try store.save(CompletedSession(
                protocolID: techniques[index % techniques.count], protocolVersion: 1, paceID: "steady", plannedSeconds: minutes * 60, completedSeconds: minutes * 60,
                startedAt: start, endedAt: start.addingTimeInterval(Double(minutes) * 60), timeZone: calendar.timeZone.identifier, outcome: .completed, source: .recommendation, stressBefore: stress,
                feedback: feelings.isEmpty ? nil : SessionFeedback(feelings: feelings, pace: .comfortable, again: .yes, recordedAt: start)
            ))
        }
    }
}

final class SampleCalendar: CalendarService {
    private let allows: Bool
    private let now: Date
    private(set) var permission: PermissionState = .notAsked

    init(allows: Bool, now: Date) {
        self.allows = allows
        self.now = now
    }

    func requestAccess() async -> PermissionState {
        permission = allows ? .granted : .denied
        return permission
    }

    var calendars: [CalendarSource] {
        permission == .granted ? [
            CalendarSource(id: "Geburtstage", name: "Geburtstage", account: "iCloud", color: .pink),
            CalendarSource(id: "Privat", name: "Privat", account: "iCloud", color: .blue),
            CalendarSource(id: "Team", name: "Team", account: "Google", color: .orange)
        ].sorted { ($0.account, $0.name) < ($1.account, $1.name) } : []
    }

    func busyIntervals(in range: DateInterval, excluding: Set<String>) async -> [BusyInterval] {
        await entries(in: range, excluding: excluding).filter { $0.treatment == .counts }.map { BusyInterval(start: $0.start, end: $0.end) }
    }

    func entries(in range: DateInterval, excluding: Set<String>) async -> [CalendarEntry] {
        guard permission == .granted else { return [] }
        let day = 24 * 60
        return [
            entry("Design Review", "Team", .orange, at: 12, minutes: 30),
            entry("Workshop", "Team", .orange, at: 90, minutes: 60),
            entry("Zahnärztin", "Privat", .blue, at: 240, minutes: 45),
            entry("Newsletter", "Team", .orange, at: 170, minutes: 30, isDeclined: true),
            entry("Mika", "Geburtstage", .pink, at: day, minutes: day, isAllDay: true),
            entry("Zug nach Hamburg", "Privat", .blue, at: day + 60, minutes: 150, isMarkedFree: true)
        ].filter { !excluding.contains($0.calendarName) }
    }

    private func entry(_ title: String, _ calendarName: String, _ color: Color, at offset: Int, minutes: Int, isAllDay: Bool = false, isMarkedFree: Bool = false, isDeclined: Bool = false) -> CalendarEntry {
        var start = now.addingTimeInterval(Double(offset) * 60)
        if isAllDay { start = Calendar.current.startOfDay(for: start) }
        let end = start.addingTimeInterval(Double(minutes) * 60 - (isAllDay ? 1 : 0))
        return CalendarEntry(
            id: title, title: title, calendarName: calendarName, color: color, start: start, end: end,
            treatment: CalendarTreatment(start: start, end: end, isAllDay: isAllDay, isMarkedFree: isMarkedFree, isDeclined: isDeclined)
        )
    }

    var changes: AsyncStream<Void> { AsyncStream { $0.finish() } }
}

final class SampleHealth: HealthService {
    var isAvailable: Bool { true }
    private(set) var canSaveSessions = false
    private(set) var saved: [UUID] = []

    func requestSaving() async -> Bool {
        canSaveSessions = true
        return true
    }

    func requestReading() async {}
    func saveMindfulSession(start: Date, end: Date, id: UUID) async throws { saved.append(id) }
    func context(now: Date, calendar: Calendar) async -> HealthContext? { nil }
    func trends(days: Int, now: Date, calendar: Calendar) async -> HealthTrends { HealthTrends() }
}

final class SampleReminders: ReminderService {
    private(set) var pending: [PlannedReminder] = []
    private var state: PermissionState = .notAsked
    func permission() async -> PermissionState { state }

    func requestAccess() async -> PermissionState {
        state = .granted
        return state
    }

    func replace(with reminders: [PlannedReminder]) async { pending = reminders }
    func removeAll() async { pending = [] }
    func revoke() { state = .denied }
}
#endif
