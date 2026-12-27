import Foundation

public struct PlannedReminder: Hashable, Identifiable, Sendable {
    public var id: String
    public var kind: ReminderKind
    public var date: Date
    public var protocolID: String?
    public var minutes: Int
    /// Picks one of several neutral texts. The texts themselves are localised by the app.
    public var textVariant: Int
}

/// Decides which reminders exist. Knows nothing about the notification system that delivers them.
public struct ReminderPlanner: Sendable {
    /// iOS keeps at most 64 pending local notifications.
    public static let systemLimit = 60
    public var meetingLeadMinutes = 6
    public var minimumSpacingMinutes = 60

    public init() {}

    public func plan(now: Date, sessions: [ScheduledSession], availability: CalendarAvailability?, preferences: NotificationPreferences, schedule: DailySchedule, calendar: Calendar) -> [PlannedReminder] {
        guard preferences.isEnabled, preferences.maxPerDay > 0 else { return [] }

        var candidates = sessions.filter { !$0.isDone }.map { session in
            PlannedReminder(id: "routine-\(session.id)", kind: session.moment == .evening ? .windDown : .routine, date: session.date,
                            protocolID: session.protocolID, minutes: session.minutes, textVariant: variant(session.date, calendar))
        }
        candidates += meetingReminders(availability: availability, schedule: schedule, calendar: calendar)

        let allowed = candidates
            .filter { preferences.kinds.contains($0.kind) }
            .filter { !TimeOfDay(date: $0.date, calendar: calendar).isWithin(preferences.quietStart, preferences.quietEnd) }
            .filter { reminder in preferences.pausedUntil.map { reminder.date >= $0 } ?? true }
            // The routine someone set up themselves goes before anything we came up with.
            .sorted { ($0.kind == .beforeMeeting ? 1 : 0, $0.date, $0.id) < ($1.kind == .beforeMeeting ? 1 : 0, $1.date, $1.id) }

        var accepted: [PlannedReminder] = []
        for reminder in allowed {
            let sameDay = accepted.filter { calendar.isDate($0.date, inSameDayAs: reminder.date) }
            guard sameDay.count < preferences.maxPerDay else { continue }
            guard sameDay.allSatisfy({ abs($0.date.timeIntervalSince(reminder.date)) >= Double(minimumSpacingMinutes) * 60 }) else { continue }
            accepted.append(reminder)
        }
        // The daily limit counts what already fired today, so the past is dropped only now.
        return Array(accepted.filter { $0.date > now }.sorted { $0.date < $1.date }.prefix(Self.systemLimit))
    }

    /// At most one per day, and only with real room before the appointment.
    private func meetingReminders(availability: CalendarAvailability?, schedule: DailySchedule, calendar: Calendar) -> [PlannedReminder] {
        guard let availability else { return [] }
        var days: Set<DateComponents> = []
        return availability.busy.compactMap { event in
            let start = TimeOfDay(date: event.start, calendar: calendar)
            guard start.isWithin(schedule.wake.adding(minutes: 60), schedule.bed) else { return nil }
            let minutes = 2
            let date = event.start.addingTimeInterval(-Double(meetingLeadMinutes + minutes) * 60)
            guard availability.range.contains(date), availability.isFree(from: date.addingTimeInterval(-15 * 60), to: event.start) else { return nil }
            guard days.insert(calendar.dateComponents([.year, .month, .day], from: event.start)).inserted else { return nil }
            return PlannedReminder(id: "meeting-\(Int(event.start.timeIntervalSince1970))", kind: .beforeMeeting, date: date, protocolID: nil, minutes: minutes, textVariant: 0)
        }
    }

    private func variant(_ date: Date, _ calendar: Calendar) -> Int { calendar.ordinality(of: .day, in: .era, for: date) ?? 0 }
}
