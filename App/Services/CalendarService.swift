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

/// One calendar someone can switch on or off, such as "Work" in a Google account.
struct CalendarSource: Identifiable, Hashable {
    var id: String
    var name: String
    var account: String
    var color: Color
}

protocol CalendarService: AnyObject {
    var permission: PermissionState { get }
    func requestAccess() async -> PermissionState
    /// Every calendar on the device, sorted by account and name.
    var calendars: [CalendarSource] { get }
    /// What planning works with. Only times, no titles, places, notes or guests. Excluded calendars are not read at all.
    func busyIntervals(in range: DateInterval, excluding: Set<String>) async -> [BusyInterval]
    /// Everything that was looked at, with titles, including what does not count. For the page that shows it.
    func entries(in range: DateInterval, excluding: Set<String>) async -> [CalendarEntry]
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

    var calendars: [CalendarSource] {
        guard permission == .granted else { return [] }
        return store.calendars(for: .event)
            .map { CalendarSource(id: $0.calendarIdentifier, name: $0.title, account: $0.source?.title ?? "", color: $0.cgColor.map { Color(cgColor: $0) } ?? .secondary) }
            .sorted { ($0.account.lowercased(), $0.name.lowercased(), $0.id) < ($1.account.lowercased(), $1.name.lowercased(), $1.id) }
    }

    func busyIntervals(in range: DateInterval, excluding: Set<String>) async -> [BusyInterval] {
        events(in: range, excluding: excluding).filter { Self.treatment(of: $0) == .counts }.map { BusyInterval(start: $0.startDate, end: $0.endDate) }
    }

    func entries(in range: DateInterval, excluding: Set<String>) async -> [CalendarEntry] {
        events(in: range, excluding: excluding).map { event in
            CalendarEntry(
                // Repeating events share one identifier.
                id: "\(event.calendarItemIdentifier)-\(event.startDate.timeIntervalSince1970)", title: event.title ?? "", calendarName: event.calendar?.title ?? "",
                color: event.calendar?.cgColor.map { Color(cgColor: $0) } ?? .secondary, start: event.startDate, end: event.endDate, treatment: Self.treatment(of: event)
            )
        }
    }

    private func events(in range: DateInterval, excluding: Set<String>) -> [EKEvent] {
        guard permission == .granted else { return [] }
        let wanted = store.calendars(for: .event).filter { !excluding.contains($0.calendarIdentifier) }
        // Asking EventKit for no calendars would mean asking for all of them.
        guard !wanted.isEmpty else { return [] }
        return store.events(matching: store.predicateForEvents(withStart: range.start, end: range.end, calendars: wanted))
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
