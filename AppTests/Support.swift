import Foundation
import LentoCore
@testable import Lento

/// Time that only moves when a test says so.
final class ManualTime: TimeSource {
    var now: Date
    var monotonic = 0.0
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.firstWeekday = 2
        return calendar
    }()

    /// A Tuesday afternoon.
    init(_ text: String = "2026-12-29T14:10:00+01:00") { now = try! Date(text, strategy: .iso8601) }

    func advance(_ seconds: Double) {
        now += seconds
        monotonic += seconds
    }
}

final class SilentGuide: GuidanceOutput, AudioInterruptions {
    var onInterruption: (() -> Void)?
    private(set) var phases: [PhaseKind] = []
    private(set) var hushed = 0
    private(set) var finished = 0
    func prepare(_ preferences: GuidancePreferences) async {}
    func phase(_ phase: BreathworkPhase) { phases.append(phase.kind) }
    func hush() { hushed += 1 }
    func resume() {}
    func finish() { finished += 1 }
    func shutDown() {}
}

final class RevocableCalendar: CalendarService {
    var permission: PermissionState = .notAsked
    var changes: AsyncStream<Void> { AsyncStream { $0.finish() } }

    func requestAccess() async -> PermissionState {
        permission = .granted
        return permission
    }

    /// Answers even without permission, so the app itself has to stop asking.
    let calendars = [CalendarSource(id: "home", name: "Home", account: "Local", color: .blue)]
    func busyIntervals(in range: DateInterval, excluding: Set<String>) async -> [BusyInterval] { [BusyInterval(start: range.start + 3600, end: range.start + 7200)] }
    func entries(in range: DateInterval, excluding: Set<String>) async -> [CalendarEntry] {
        [CalendarEntry(id: "1", title: "Private", calendarName: "Home", color: .blue, start: range.start + 3600, end: range.start + 7200, treatment: .counts)]
    }
}

struct TestApp {
    let time: ManualTime
    let store: any LentoStore
    let reminders = SampleReminders()
    let health = SampleHealth()
    let guide = SilentGuide()
    let model: AppModel

    init(time: ManualTime = ManualTime(), store: (any LentoStore)? = nil, allowsCalendar: Bool = true, calendar: (any CalendarService)? = nil) throws {
        self.time = time
        self.store = try store ?? SwiftDataStore(inMemory: true)
        let library = try ContentLibrary.load { try Data(contentsOf: Bundle.main.url(forResource: $0, withExtension: nil)!) }
        model = AppModel(library: library, services: AppServices(
            time: time, store: self.store, calendar: calendar ?? SampleCalendar(allows: allowsCalendar, now: time.now), health: health, reminders: reminders, audio: guide, haptics: SilentGuide()
        ))
    }

    func session(_ id: String = "long-exhale", feelings: Set<Feeling> = []) -> CompletedSession {
        CompletedSession(
            protocolID: id, protocolVersion: 1, paceID: "steady", plannedSeconds: 180, completedSeconds: 180, startedAt: time.now, endedAt: time.now.addingTimeInterval(180),
            timeZone: "Europe/Berlin", outcome: .completed, source: .library, feedback: feelings.isEmpty ? nil : SessionFeedback(feelings: feelings, recordedAt: time.now)
        )
    }
}

/// Waits for something that happens on another turn of the main actor.
func eventually(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<150 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return condition()
}
