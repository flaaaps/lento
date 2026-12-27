import Foundation
import Testing
@testable import LentoCore

@Suite("Scheduling")
struct SchedulingTests {
    let engine = SchedulingEngine()
    let tuesday = date("2026-12-29T00:00:00+01:00")

    private func request(_ slots: [RoutineSlot], day: Date? = nil, days: Int = 1, busy: [(String, String)] = [], zone: String = "Europe/Berlin", configure: (inout SchedulingEngine.Request) -> Void = { _ in }) -> SchedulingEngine.Request {
        let day = day ?? tuesday
        var request = SchedulingEngine.Request(firstDay: day, days: days, calendar: calendar(zone), routine: UserRoutine(slots: slots), schedule: DailySchedule())
        if !busy.isEmpty {
            request.availability = CalendarAvailability(range: DateInterval(start: day, duration: Double(days) * 86_400), events: busy.map { BusyInterval(start: date($0.0), end: date($0.1)) })
        }
        configure(&request)
        return request
    }

    private func pause(_ time: TimeOfDay, flexibility: Int = 30, days: DayRule = .everyDay, minutes: Int = 3) -> RoutineSlot {
        RoutineSlot(moment: .pause, days: days, time: time, flexibilityMinutes: flexibility, minutes: minutes)
    }

    @Test func usesTheUsualTimeWithoutACalendar() {
        let plan = engine.plan(request([pause(TimeOfDay(12, 30))]))
        #expect(plan.map(\.date) == [date("2026-12-29T12:30:00+01:00")])
        #expect(plan.first?.wasMoved == false)
    }

    @Test func movesAroundAMeetingWithABuffer() {
        let plan = engine.plan(request([pause(TimeOfDay(12, 30))], busy: [("2026-12-29T12:15:00+01:00", "2026-12-29T12:45:00+01:00")]))
        #expect(plan.first?.date == date("2026-12-29T12:50:00+01:00"))
        #expect(plan.first?.wasMoved == true)
    }

    @Test func overlappingMeetingsAreMerged() {
        let plan = engine.plan(request([pause(TimeOfDay(12, 30), flexibility: 60)], busy: [
            ("2026-12-29T12:00:00+01:00", "2026-12-29T12:40:00+01:00"), ("2026-12-29T12:30:00+01:00", "2026-12-29T13:00:00+01:00"),
        ]))
        #expect(plan.first?.date == date("2026-12-29T13:05:00+01:00"))
    }

    @Test func aFullDayStaysEmpty() {
        #expect(engine.plan(request([pause(TimeOfDay(12, 30))], busy: [("2026-12-29T08:00:00+01:00", "2026-12-29T18:00:00+01:00")])).isEmpty)
    }

    @Test func workdaysAndFreeDaysAreDifferent() {
        let plan = engine.plan(request([pause(TimeOfDay(12, 30), days: .workdays), pause(TimeOfDay(10), days: .freeDays)], days: 7))
        #expect(plan.count == 7)
        #expect(plan.filter { calendar().component(.hour, from: $0.date) == 10 }.count == 2)
    }

    @Test func neverMovesIntoTheNight() {
        let slot = RoutineSlot(moment: .evening, days: .everyDay, time: TimeOfDay(21, 45), flexibilityMinutes: 60, minutes: 5)
        let plan = engine.plan(request([slot], busy: [("2026-12-29T21:30:00+01:00", "2026-12-29T22:00:00+01:00")]))
        #expect(plan.first?.date == date("2026-12-29T21:20:00+01:00"))
    }

    @Test func sessionsKeepTheirDistance() {
        #expect(engine.plan(request([pause(TimeOfDay(12, 30), flexibility: 0), pause(TimeOfDay(12, 45), flexibility: 0)])).count == 1)
    }

    @Test func daylightSavingChanges() {
        // 29 March 2026: 02:00 to 03:00 does not exist. 25 October 2026: it exists twice.
        let spring = engine.plan(request([pause(TimeOfDay(12, 30))], day: date("2026-03-28T00:00:00+01:00"), days: 3))
        #expect(spring.map(\.date) == [date("2026-03-28T12:30:00+01:00"), date("2026-03-29T12:30:00+02:00"), date("2026-03-30T12:30:00+02:00")])
        let skipped = TimeOfDay(2, 30).date(on: date("2026-03-29T00:00:00+01:00"), calendar: calendar())
        #expect(skipped == date("2026-03-29T03:00:00+02:00"))
        let autumn = engine.plan(request([pause(TimeOfDay(12, 30))], day: date("2026-10-25T00:00:00+02:00")))
        #expect(autumn.map(\.date) == [date("2026-10-25T12:30:00+01:00")])
    }

    @Test func followsTheTimeZone() {
        let plan = engine.plan(request([pause(TimeOfDay(12, 30))], day: date("2026-12-29T00:00:00-05:00"), zone: "America/New_York"))
        #expect(plan.first?.date == date("2026-12-29T12:30:00-05:00"))
    }

    @Test func completedSessionsCountOnce() {
        let done = session("small-pause", at: date("2026-12-29T12:10:00+01:00"))
        let plan = engine.plan(request([pause(TimeOfDay(12, 30)), pause(TimeOfDay(13, 30))]) { $0.history = [done] })
        #expect(plan.map(\.isDone) == [true, false])
    }

    @Test func findsAGapBetweenMeetings() {
        let availability = CalendarAvailability(range: DateInterval(start: tuesday, duration: 86_400), events: [
            BusyInterval(start: date("2026-12-29T10:00:00+01:00"), end: date("2026-12-29T11:00:00+01:00")),
            BusyInterval(start: date("2026-12-29T11:10:00+01:00"), end: date("2026-12-29T12:00:00+01:00")),
            BusyInterval(start: date("2026-12-29T12:30:00+01:00"), end: date("2026-12-29T13:00:00+01:00")),
        ])
        let gap = engine.nextOpportunity(after: date("2026-12-29T09:00:00+01:00"), minutes: 5, availability: availability, schedule: DailySchedule(), calendar: calendar())
        #expect(gap?.start == date("2026-12-29T12:05:00+01:00"))
        #expect(engine.nextOpportunity(after: tuesday, minutes: 5, availability: nil, schedule: DailySchedule(), calendar: calendar()) == nil)
    }

    @Test func suggestionsStayWithinTheDailyBudget() {
        var profile = UserProfile()
        profile.goals = Set(UserGoal.allCases)
        profile.preferredMinutes = 5
        profile.dailyMinutes = 5
        #expect(RoutineSuggester.suggest(for: profile).slots.count == 1)
        profile.dailyMinutes = 20
        #expect(RoutineSuggester.suggest(for: profile).slots.reduce(0) { $0 + $1.minutes } <= 20)
        #expect(RoutineSuggester.suggest(for: UserProfile()).slots.count == 1)
    }

    @Test func timesCrossMidnight() {
        #expect(TimeOfDay(23, 30).isWithin(TimeOfDay(22), TimeOfDay(7)))
        #expect(TimeOfDay(6, 59).isWithin(TimeOfDay(22), TimeOfDay(7)))
        #expect(!TimeOfDay(12).isWithin(TimeOfDay(22), TimeOfDay(7)))
        #expect(TimeOfDay(23).minutes(until: TimeOfDay(1)) == 120)
    }
}

@Suite("Reminders")
struct ReminderTests {
    let day = date("2026-12-29T00:00:00+01:00")

    private func sessions(_ times: [TimeOfDay], moment: RoutineMoment = .pause) -> [ScheduledSession] {
        times.map { ScheduledSession(id: "\($0.minutes)", slotID: UUID(), moment: moment, date: $0.date(on: day, calendar: calendar()), minutes: 3, wasMoved: false) }
    }

    private func plan(_ sessions: [ScheduledSession], now: Date? = nil, busy: [BusyInterval]? = nil, configure: (inout NotificationPreferences) -> Void = { _ in }) -> [PlannedReminder] {
        var preferences = NotificationPreferences()
        preferences.isEnabled = true
        configure(&preferences)
        let availability = busy.map { CalendarAvailability(range: DateInterval(start: day, duration: 86_400), events: $0) }
        return ReminderPlanner().plan(now: now ?? day, sessions: sessions, availability: availability, preferences: preferences, schedule: DailySchedule(), calendar: calendar())
    }

    @Test func nothingWithoutConsent() { #expect(plan(sessions([TimeOfDay(12)])) { $0.isEnabled = false }.isEmpty) }

    @Test func respectsQuietHoursLimitAndPause() {
        #expect(plan(sessions([TimeOfDay(6), TimeOfDay(12), TimeOfDay(22, 30)])).count == 1)
        #expect(plan(sessions([TimeOfDay(9), TimeOfDay(12), TimeOfDay(15), TimeOfDay(18)])).count == 2)
        #expect(plan(sessions([TimeOfDay(12), TimeOfDay(18)])) { $0.pausedUntil = TimeOfDay(15).date(on: day, calendar: calendar()) }.count == 1)
        #expect(plan(sessions([TimeOfDay(21)], moment: .evening)) { $0.kinds = [.routine] }.isEmpty)
    }

    @Test func replanningDoesNotExceedTheDailyLimit() {
        let later = plan(sessions([TimeOfDay(9), TimeOfDay(12), TimeOfDay(15), TimeOfDay(18)]), now: TimeOfDay(13).date(on: day, calendar: calendar()))
        #expect(later.isEmpty, "Both reminders of the day were already delivered")
    }

    @Test func finishedSessionsAreNotAnnounced() {
        var done = sessions([TimeOfDay(12)])
        done[0].completedSessionID = UUID()
        #expect(plan(done).isEmpty)
    }

    @Test func meetingRemindersAreOptInAndRare() {
        let meetings = [10, 13, 16].map { hour in
            let start = TimeOfDay(hour).date(on: day, calendar: calendar())
            return BusyInterval(start: start, end: start.addingTimeInterval(1800))
        }
        #expect(plan([], busy: meetings).isEmpty)
        let enabled = plan([], busy: meetings) { $0.kinds = [.beforeMeeting] }
        #expect(enabled.count == 1)
        #expect(enabled.first?.date == TimeOfDay(9, 52).date(on: day, calendar: calendar()))
    }
}
