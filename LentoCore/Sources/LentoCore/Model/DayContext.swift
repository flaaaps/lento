import Foundation

/// A block of time that is taken. Deliberately has no title, location or attendees.
public struct BusyInterval: Codable, Hashable, Sendable {
    public var start: Date
    public var end: Date
    public var isAllDay: Bool

    public init(start: Date, end: Date, isAllDay: Bool = false) {
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
    }
}

/// Whether a calendar entry takes up time, and if not, why.
///
/// The only place that decides this, so what the app shows about the calendar is what it really uses.
public enum CalendarTreatment: Hashable, Sendable, CaseIterable {
    case counts, allDay, markedFree, declined, cancelled, noDuration

    public init(start: Date, end: Date, isAllDay: Bool = false, isMarkedFree: Bool = false, isDeclined: Bool = false, isCancelled: Bool = false) {
        if isCancelled { self = .cancelled }
        else if isDeclined { self = .declined }
        else if isAllDay { self = .allDay }
        else if isMarkedFree { self = .markedFree }
        else if end <= start { self = .noDuration }
        else { self = .counts }
    }
}

/// What the calendar knows for a range. Outside of `range` nothing is known, which is not the same as free.
public struct CalendarAvailability: Codable, Hashable, Sendable {
    public var range: DateInterval
    /// Merged, sorted and without all-day entries, which mark a day rather than block it.
    public var busy: [BusyInterval]

    public init(range: DateInterval, events: [BusyInterval]) {
        self.range = range
        var merged: [BusyInterval] = []
        for event in events.filter({ !$0.isAllDay && $0.end > $0.start }).sorted(by: { $0.start < $1.start }) {
            if var last = merged.last, event.start <= last.end {
                last.end = max(last.end, event.end)
                merged[merged.count - 1] = last
            } else {
                merged.append(event)
            }
        }
        busy = merged
    }

    public func isBusy(at date: Date) -> Bool { busy.contains { $0.start <= date && date < $0.end } }

    public func nextStart(after date: Date) -> Date? { busy.first { $0.start > date }?.start }

    public func isFree(from start: Date, to end: Date) -> Bool { !busy.contains { $0.start < end && start < $0.end } }

    public func busyMinutes(on day: Date, calendar: Calendar) -> Int {
        guard let interval = calendar.dateInterval(of: .day, for: day) else { return 0 }
        let seconds = busy.reduce(0.0) { sum, event in
            sum + max(0, min(event.end, interval.end).timeIntervalSince(max(event.start, interval.start)))
        }
        return Int(seconds / 60)
    }
}

/// Optional context from a health store. Missing values stay missing.
///
/// Heart rate and HRV are absent on purpose: they depend on too many things to steer a recommendation.
public struct HealthContext: Codable, Hashable, Sendable {
    public var sleepMinutes: Int?
    public var measuredAt: Date?

    public init(sleepMinutes: Int? = nil, measuredAt: Date? = nil) {
        self.sleepMinutes = sleepMinutes
        self.measuredAt = measuredAt
    }

    public func freshSleepMinutes(now: Date, maxAgeHours: Int) -> Int? {
        guard let sleepMinutes, let measuredAt, sleepMinutes > 0 else { return nil }
        let age = now.timeIntervalSince(measuredAt)
        return age >= 0 && age <= Double(maxAgeHours) * 3600 ? sleepMinutes : nil
    }
}
