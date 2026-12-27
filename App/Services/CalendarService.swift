import EventKit
import LentoCore
import SwiftUI

enum PermissionState { case notAsked, granted, denied, unavailable }

/// A calendar entry the way its owner knows it. Only ever for showing it to them: never saved, never logged and never
/// passed to the engines, which get `BusyInterval` instead.
struct CalendarEntry: Identifiable, Hashable {
    var id: String
    var title: String
    var calendarName: String
    var color: Color
    var start: Date
    var end: Date
    var treatment: CalendarTreatment
}

protocol CalendarService: AnyObject {
    var permission: PermissionState { get }
    func requestAccess() async -> PermissionState
    /// What planning works with. Only times, no titles, places, notes or guests.
    func busyIntervals(in range: DateInterval) async -> [BusyInterval]
    /// Everything that was looked at, with titles, including what does not count. For the page that shows it.
    func entries(in range: DateInterval) async -> [CalendarEntry]
    /// Yields whenever the calendar database changed.
    var changes: AsyncStream<Void> { get }
}

final class EventKitCalendarService: CalendarService {
    private let store = EKEventStore()

    var permission: PermissionState {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notAsked
        // Write-only access cannot see free time, so for us it is a no.
        default: .denied
        }
    }

    func requestAccess() async -> PermissionState {
        _ = try? await store.requestFullAccessToEvents()
        return permission
    }

    func busyIntervals(in range: DateInterval) async -> [BusyInterval] {
        events(in: range).filter { Self.treatment(of: $0) == .counts }.map { BusyInterval(start: $0.startDate, end: $0.endDate) }
    }

    func entries(in range: DateInterval) async -> [CalendarEntry] {
        events(in: range).map { event in
            CalendarEntry(
                // Repeating events share one identifier.
                id: "\(event.calendarItemIdentifier)-\(event.startDate.timeIntervalSince1970)", title: event.title ?? "", calendarName: event.calendar?.title ?? "",
                color: event.calendar?.cgColor.map { Color(cgColor: $0) } ?? .secondary, start: event.startDate, end: event.endDate, treatment: Self.treatment(of: event)
            )
        }
    }

    private func events(in range: DateInterval) -> [EKEvent] {
        guard permission == .granted else { return [] }
        return store.events(matching: store.predicateForEvents(withStart: range.start, end: range.end, calendars: nil))
    }

    var changes: AsyncStream<Void> {
        AsyncStream { continuation in
            let task = Task {
                for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged).map({ _ in () }) { continuation.yield() }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func treatment(of event: EKEvent) -> CalendarTreatment {
        CalendarTreatment(
            start: event.startDate, end: event.endDate, isAllDay: event.isAllDay, isMarkedFree: event.availability == .free,
            isDeclined: event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } ?? false, isCancelled: event.status == .canceled
        )
    }
}
