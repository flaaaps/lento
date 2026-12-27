import EventKit
import LentoCore

enum PermissionState { case notAsked, granted, denied, unavailable }

protocol CalendarService: AnyObject {
    var permission: PermissionState { get }
    func requestAccess() async -> PermissionState
    /// Only times. Titles, places, notes and guests never leave this service.
    func busyIntervals(in range: DateInterval) async -> [BusyInterval]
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
        guard permission == .granted else { return [] }
        let predicate = store.predicateForEvents(withStart: range.start, end: range.end, calendars: nil)
        return store.events(matching: predicate).compactMap { event in
            guard event.status != .canceled, event.availability != .free, !Self.declined(event) else { return nil }
            return BusyInterval(start: event.startDate, end: event.endDate, isAllDay: event.isAllDay)
        }
    }

    var changes: AsyncStream<Void> {
        AsyncStream { continuation in
            let task = Task {
                for await _ in NotificationCenter.default.notifications(named: .EKEventStoreChanged).map({ _ in () }) { continuation.yield() }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func declined(_ event: EKEvent) -> Bool {
        event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } ?? false
    }
}
