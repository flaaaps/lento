import Foundation

public struct ScheduledSession: Hashable, Identifiable, Sendable {
    /// Stable for a slot and day, so replanning replaces instead of duplicating.
    public var id: String
    public var slotID: UUID
    public var moment: RoutineMoment
    public var date: Date
    public var minutes: Int
    public var protocolID: String?
    /// Moved away from the usual time to fit around something else.
    public var wasMoved: Bool
    public var completedSessionID: UUID?

    public var isDone: Bool { completedSessionID != nil }
}

/// Finds a place for routine sessions. If a day has no room, it returns nothing for it.
///
/// Placement does not depend on the current time. Asking again an hour later gives the same answer unless the
/// calendar or the routine changed, which is what keeps reminders from firing twice.
public struct SchedulingEngine: Sendable {
    public struct Request: Sendable {
        public var firstDay: Date
        public var days: Int
        public var calendar: Calendar
        public var routine: UserRoutine
        public var schedule: DailySchedule
        public var availability: CalendarAvailability?
        public var history: [CompletedSession]
        public var quietStart: TimeOfDay
        public var quietEnd: TimeOfDay

        public init(firstDay: Date, days: Int, calendar: Calendar, routine: UserRoutine, schedule: DailySchedule, availability: CalendarAvailability? = nil, history: [CompletedSession] = [], quietStart: TimeOfDay = TimeOfDay(22), quietEnd: TimeOfDay = TimeOfDay(7, 30)) {
            self.firstDay = firstDay
            self.days = days
            self.calendar = calendar
            self.routine = routine
            self.schedule = schedule
            self.availability = availability
            self.history = history
            self.quietStart = quietStart
            self.quietEnd = quietEnd
        }
    }

    public var bufferMinutes: Int
    public var minimumGapMinutes: Int
    public var stepMinutes = 5

    public init(bufferMinutes: Int = 5, minimumGapMinutes: Int = 45) {
        self.bufferMinutes = bufferMinutes
        self.minimumGapMinutes = minimumGapMinutes
    }

    public func plan(_ request: Request) -> [ScheduledSession] {
        let start = request.calendar.startOfDay(for: request.firstDay)
        return (0..<max(0, request.days)).flatMap { offset -> [ScheduledSession] in
            guard let day = request.calendar.date(byAdding: .day, value: offset, to: start) else { return [] }
            return plan(day: day, request: request)
        }
    }

    private func plan(day: Date, request: Request) -> [ScheduledSession] {
        let calendar = request.calendar
        let weekday = Weekday(date: day, calendar: calendar)
        let slots = request.routine.slots
            .filter { $0.isEnabled && $0.days.includes(weekday, schedule: request.schedule) }
            .sorted { ($0.time, $0.id.uuidString) < ($1.time, $1.id.uuidString) }

        var placed: [ScheduledSession] = []
        for slot in slots {
            guard let date = place(slot, day: day, taken: placed, request: request) else { continue }
            let usual = slot.time.date(on: day, calendar: calendar)
            placed.append(ScheduledSession(
                id: "\(slot.id.uuidString)-\(Self.dayKey(day, calendar: calendar))", slotID: slot.id, moment: slot.moment, date: date,
                minutes: slot.minutes, protocolID: slot.protocolID, wasMoved: abs(date.timeIntervalSince(usual)) >= 60, completedSessionID: nil
            ))
        }
        return matchCompleted(placed, day: day, request: request)
    }

    private func place(_ slot: RoutineSlot, day: Date, taken: [ScheduledSession], request: Request) -> Date? {
        let preferred = slot.time.date(on: day, calendar: request.calendar)
        let reach = request.schedule.isFlexible ? slot.flexibilityMinutes * 2 : slot.flexibilityMinutes
        let offsets = [0] + stride(from: stepMinutes, through: max(0, reach), by: stepMinutes).flatMap { [$0, -$0] }
        for offset in offsets {
            let start = preferred.addingTimeInterval(Double(offset) * 60)
            if fits(start: start, isMoved: offset != 0, slot: slot, day: day, taken: taken, request: request) { return start }
        }
        return nil
    }

    private func fits(start: Date, isMoved: Bool, slot: RoutineSlot, day: Date, taken: [ScheduledSession], request: Request) -> Bool {
        let calendar = request.calendar
        let end = start.addingTimeInterval(Double(slot.minutes) * 60)
        if isMoved {
            // A time someone chose is respected. We never move a session into the night or into quiet hours ourselves.
            guard calendar.isDate(start, inSameDayAs: day) else { return false }
            let time = TimeOfDay(date: start, calendar: calendar)
            let finish = TimeOfDay(date: end, calendar: calendar)
            guard time.isWithin(request.schedule.wake, request.schedule.bed), finish.isWithin(request.schedule.wake, request.schedule.bed) else { return false }
            guard !time.isWithin(request.quietStart, request.quietEnd) || slot.time.isWithin(request.quietStart, request.quietEnd) else { return false }
        }
        let gap = Double(minimumGapMinutes) * 60
        for other in taken {
            let otherEnd = other.date.addingTimeInterval(Double(other.minutes) * 60)
            if start < otherEnd.addingTimeInterval(gap), other.date < end.addingTimeInterval(gap) { return false }
        }
        guard let availability = request.availability, availability.range.contains(start) else { return true }
        let buffer = Double(bufferMinutes) * 60
        return availability.isFree(from: start.addingTimeInterval(-buffer), to: end.addingTimeInterval(buffer))
    }

    /// A session counts for the closest slot it could belong to. Each session is used once.
    private func matchCompleted(_ plan: [ScheduledSession], day: Date, request: Request) -> [ScheduledSession] {
        var open = request.history
            .filter { $0.outcome == .completed && request.calendar.isDate($0.startedAt, inSameDayAs: day) }
            .sorted { $0.startedAt < $1.startedAt }
        return plan.map { item in
            var item = item
            let reach = 2.0 * 3600
            guard let match = open.indices
                .filter({ abs(open[$0].startedAt.timeIntervalSince(item.date)) <= reach })
                .min(by: { abs(open[$0].startedAt.timeIntervalSince(item.date)) < abs(open[$1].startedAt.timeIntervalSince(item.date)) })
            else { return item }
            item.completedSessionID = open.remove(at: match).id
            return item
        }
    }

    /// The next gap between two calendar entries today. Without a calendar there is nothing to say.
    public func nextOpportunity(after now: Date, minutes: Int, availability: CalendarAvailability?, schedule: DailySchedule, calendar: Calendar) -> DateInterval? {
        guard let availability, let endOfDay = calendar.dateInterval(of: .day, for: now)?.end else { return nil }
        let buffer = Double(bufferMinutes) * 60
        let needed = Double(minutes) * 60 + 2 * buffer
        let upcoming = availability.busy.filter { $0.end > now && $0.start < endOfDay }
        for (current, next) in zip(upcoming, upcoming.dropFirst()) {
            let start = max(current.end, now)
            guard next.start.timeIntervalSince(start) >= needed else { continue }
            let time = TimeOfDay(date: start, calendar: calendar)
            guard time.isWithin(schedule.wake, schedule.bed) else { continue }
            return DateInterval(start: start.addingTimeInterval(buffer), end: next.start.addingTimeInterval(-buffer))
        }
        return nil
    }

    static func dayKey(_ day: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}

/// A first routine built from onboarding answers. A suggestion the person can edit or throw away.
public enum RoutineSuggester {
    public static func suggest(for profile: UserProfile) -> UserRoutine {
        let schedule = profile.schedule
        let budget = profile.dailyMinutes
        let length = min(profile.preferredMinutes, budget)
        var slots: [RoutineSlot] = []

        let wantsEvening = !profile.goals.isDisjoint(with: [.eveningRoutine, .switchOff]) || profile.schedule.preferredParts.contains(.evening)
        let wantsBreak = !profile.goals.isDisjoint(with: [.consciousBreaks, .focus, .lessStress])
        let wantsMorning = profile.goals.contains(.regularPractice) || profile.schedule.preferredParts.contains(.morning)

        if wantsBreak, length * (slots.count + 1) <= budget {
            let time = schedule.breaks.first ?? pauseTime(profile)
            slots.append(RoutineSlot(moment: .pause, days: schedule.isFlexible ? .everyDay : .workdays, time: time, flexibilityMinutes: 45, minutes: min(length, 5)))
        }
        if wantsEvening, length * (slots.count + 1) <= budget {
            slots.append(RoutineSlot(moment: .evening, days: .everyDay, time: schedule.bed.adding(minutes: -75), flexibilityMinutes: 30, minutes: length))
        }
        if wantsMorning, length * (slots.count + 1) <= budget, slots.count < 2 {
            slots.append(RoutineSlot(moment: .morning, days: .everyDay, time: schedule.wake.adding(minutes: 30), flexibilityMinutes: 20, minutes: length))
        }
        // One small thing is enough to start with.
        if slots.isEmpty {
            slots.append(RoutineSlot(moment: .pause, days: .everyDay, time: pauseTime(profile), flexibilityMinutes: 60, minutes: length))
        }
        return UserRoutine(slots: slots.sorted { $0.time < $1.time })
    }

    private static func pauseTime(_ profile: UserProfile) -> TimeOfDay {
        let parts = profile.stressfulParts.union(profile.schedule.preferredParts)
        if parts.contains(.midday) { return TimeOfDay(12, 45) }
        if parts.contains(.morning) { return TimeOfDay(10, 30) }
        return TimeOfDay(15, 0)
    }
}
