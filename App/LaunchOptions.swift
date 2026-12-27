import BackgroundTasks
import Foundation
import LentoCore

enum BackgroundReplanning {
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: AppLaunch.replanTask)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 8 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}

/// The normal services, or controlled ones for UI tests and screenshots. Debug builds only.
struct LaunchOptions {
    private let arguments = ProcessInfo.processInfo.arguments

    #if DEBUG
    private var isTesting: Bool { arguments.contains("-lentoTesting") }
    var isStill: Bool { isTesting }
    private func value(_ name: String) -> String? { arguments.firstIndex(of: name).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } }

    func makeStore(library: ContentLibrary) throws -> any LentoStore {
        guard isTesting else { return try SwiftDataStore() }
        let store = try SwiftDataStore(inMemory: true)
        if arguments.contains("-onboarded") || arguments.contains("-history") { try SampleData.fill(store, now: now, withHistory: arguments.contains("-history")) }
        return store
    }

    private var now: Date { value("-now").flatMap { try? Date($0, strategy: .iso8601) } ?? .now }

    func makeServices(store: any LentoStore) -> AppServices {
        guard isTesting else { return .live(store: store) }
        return AppServices(
            time: SimulatedTime(start: now, speed: value("-speed").flatMap(Double.init) ?? 1), store: store,
            calendar: SampleCalendar(allows: !arguments.contains("-denyCalendar"), now: now), health: SampleHealth(), reminders: SampleReminders(), audio: AudioGuide(), haptics: HapticGuide()
        )
    }
    #else
    var isStill: Bool { false }
    func makeStore(library: ContentLibrary) throws -> any LentoStore { try SwiftDataStore() }
    func makeServices(store: any LentoStore) -> AppServices { .live(store: store) }
    #endif
}

extension AppServices {
    static func live(store: any LentoStore) -> AppServices {
        AppServices(time: SystemTime(), store: store, calendar: EventKitCalendarService(), health: HealthKitService(), reminders: UserNotificationService(), audio: AudioGuide(), haptics: HapticGuide())
    }
}
