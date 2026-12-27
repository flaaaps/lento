#if targetEnvironment(simulator)
import EventKit
import Foundation
import LentoCore
import Testing
@testable import Lento

/// Against the calendar of iOS itself. Skipped unless the simulator may use it:
///   xcrun simctl privacy "<device>" grant calendar app.studypilot.lento
@Suite("Real calendar", .enabled(if: EKEventStore.authorizationStatus(for: .event) == .fullAccess)) struct EventKitTests {
    @Test func showsEverythingAndCountsOnlyAppointments() async throws {
        let store = EKEventStore()
        let calendar = EKCalendar(for: .event, eventStore: store)
        calendar.title = "lento tests"
        calendar.source = try #require(store.defaultCalendarForNewEvents?.source ?? store.sources.first { $0.sourceType == .local })
        try store.saveCalendar(calendar, commit: true)
        defer { try? store.removeCalendar(calendar, commit: true) }

        // Far away from anything a simulator already has.
        let day = try Date("2031-03-04T00:00:00Z", strategy: .iso8601)
        func add(_ title: String, hour: Double, hours: Double, change: (EKEvent) -> Void = { _ in }) throws {
            let event = EKEvent(eventStore: store)
            event.calendar = calendar
            event.title = title
            event.startDate = day.addingTimeInterval(hour * 3600)
            event.endDate = event.startDate.addingTimeInterval(hours * 3600)
            change(event)
            try store.save(event, span: .futureEvents, commit: true)
        }
        try add("Appointment", hour: 34, hours: 1)
        try add("Every day", hour: 38, hours: 0.5) { $0.addRecurrenceRule(EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: EKRecurrenceEnd(occurrenceCount: 3))) }
        try add("Birthday", hour: 36, hours: 1) { $0.isAllDay = true }
        try add("No length", hour: 40, hours: 0)
        if calendar.supportedEventAvailabilities.contains(.free) { try add("Free", hour: 42, hours: 1) { $0.availability = .free } }

        let service = EventKitCalendarService()
        let range = DateInterval(start: day, duration: 7 * 86_400)
        let entries = await service.entries(in: range, excluding: []).filter { $0.calendarName == "lento tests" }
        func treatments(_ title: String) -> [CalendarTreatment] { entries.filter { $0.title == title }.map(\.treatment) }
        #expect(treatments("Appointment") == [.counts])
        #expect(treatments("Every day") == [.counts, .counts, .counts])
        #expect(treatments("Birthday") == [.allDay])
        #expect(treatments("No length") == [.noDuration])
        if calendar.supportedEventAvailabilities.contains(.free) { #expect(treatments("Free") == [.markedFree]) }
        #expect(Set(entries.map(\.id)).count == entries.count, "Repeating entries can be told apart")

        let busy = await service.busyIntervals(in: range, excluding: [])
        #expect(entries.filter { $0.treatment == .counts }.allSatisfy { entry in busy.contains { $0.start == entry.start && $0.end == entry.end } })
        #expect(busy.count < entries.count)

        let own = try #require(service.calendars.first { $0.name == "lento tests" })
        #expect(await service.entries(in: range, excluding: [own.id]).allSatisfy { $0.calendarName != "lento tests" })
        #expect(await service.busyIntervals(in: range, excluding: [own.id]).count == busy.count - entries.count { $0.treatment == .counts })
        #expect(await service.entries(in: range, excluding: Set(service.calendars.map(\.id))).isEmpty, "Everything off means nothing is read, not everything")
    }
}
#endif
