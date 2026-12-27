import Foundation
import LentoCore
import Observation

/// Everything the app talks to outside itself. Built once, replaced in tests.
struct AppServices {
    var time: any TimeSource
    var store: any LentoStore
    var calendar: any CalendarService
    var health: any HealthService
    var reminders: any ReminderService
    var audio: any GuidanceOutput & AudioInterruptions
    var haptics: any GuidanceOutput
}

enum StorageNotice: Hashable {
    /// The database could not be opened. Nothing is saved until the next launch.
    case temporary
    case someUnreadable(Int)
    case saveFailed
}

/// The app's state and the only place that changes it. Rules live in LentoCore, views only read and send actions.
@Observable
final class AppModel {
    let library: ContentLibrary
    @ObservationIgnored let services: AppServices
    @ObservationIgnored let recommendations: RecommendationEngine
    @ObservationIgnored private let scheduling = SchedulingEngine()
    @ObservationIgnored private let planner = ReminderPlanner()

    private(set) var document = UserDocument()
    private(set) var sessions: [CompletedSession] = []
    private(set) var checkIns: [DailyCheckIn] = []
    private(set) var dismissals: [RecommendationDismissal] = []
    var storageNotice: StorageNotice?

    private(set) var availability: CalendarAvailability?
    private(set) var health: HealthContext?
    private(set) var recommendation: SessionRecommendation?
    private(set) var plan: [ScheduledSession] = []
    private(set) var calendarPermission: PermissionState = .notAsked
    private(set) var reminderPermission: PermissionState = .notAsked
    /// Changes at least once a minute while the app is open, so times on screen stay true.
    private(set) var now: Date
    @ObservationIgnored private var excluded: Set<String> = []
    /// Off when existing data could not be read, so that defaults never overwrite it.
    @ObservationIgnored private var savesChanges = true
    @ObservationIgnored private var replanning: Task<Void, Never>?

    init(library: ContentLibrary, services: AppServices, notice: StorageNotice? = nil) {
        self.library = library
        self.services = services
        recommendations = RecommendationEngine(library: library)
        now = services.time.now
        storageNotice = notice
        do {
            let state = try services.store.load()
            document = state.document
            sessions = state.sessions
            checkIns = state.checkIns
            dismissals = state.dismissals
            if state.unreadable > 0 { storageNotice = .someUnreadable(state.unreadable) }
        } catch {
            storageNotice = .temporary
            savesChanges = false
        }
        calendarPermission = services.calendar.permission
        refresh()
    }

    var calendar: Calendar { services.time.calendar }
    var profile: UserProfile { document.profile }
    var preferences: UserPreferences { document.preferences }
    var isOnboarded: Bool { document.onboardedAt != nil }
    var hasAcknowledgedSafety: Bool { (document.preferences.acknowledgedSafetyVersion ?? 0) >= library.safety.policyVersion }

    // MARK: Refreshing

    /// Recomputes everything derived from what we know. Cheap and synchronous.
    func refresh() {
        now = services.time.now
        recommendation = recommendations.recommend(context(excluding: excluded))
        plan = scheduling.plan(planRequest(days: 7))
    }

    /// Reads calendar and health again, then replans. Runs when the app opens or the outside world changed.
    func synchronise() async {
        calendarPermission = services.calendar.permission
        reminderPermission = await services.reminders.permission()
        availability = await loadAvailability()
        health = preferences.readsHealth ? await services.health.context(now: services.time.now, calendar: calendar) : nil
        refresh()
        await replanReminders()
    }

    /// The parts that depend on someone changing their calendar elsewhere, for as long as the app is open.
    func followOutsideChanges() async {
        for await _ in services.calendar.changes where preferences.usesCalendar { await synchronise() }
    }

    func context(excluding: Set<String> = []) -> RecommendationContext {
        RecommendationContext(
            now: services.time.now, calendar: calendar, profile: profile, gentleOnly: preferences.gentleOnly, checkIn: latestCheckIn,
            availability: availability, history: sessions, dismissals: dismissals, health: health, excluding: excluding
        )
    }

    /// The rhythm to start a technique with, if nobody picks one. Follows what was said about earlier rhythms.
    func pace(for item: BreathworkProtocol, including session: CompletedSession? = nil) -> PaceSelector.Choice {
        let history = session.map { new in sessions.filter { $0.id != new.id } + [new] } ?? sessions
        return recommendations.paces.choose(for: item, history: history, experience: profile.experience, gentleOnly: preferences.gentleOnly)
    }

    var latestCheckIn: DailyCheckIn? { checkIns.max { $0.date < $1.date } }

    /// A check-in recent enough to still describe right now.
    var currentCheckIn: DailyCheckIn? {
        guard let latest = latestCheckIn, services.time.now.timeIntervalSince(latest.date) < Double(library.rules.checkInFreshnessMinutes) * 60 else { return nil }
        return latest
    }

    var todaysPlan: [ScheduledSession] { plan.filter { calendar.isDate($0.date, inSameDayAs: now) } }

    var nextGap: DateInterval? {
        scheduling.nextOpportunity(after: now, minutes: profile.preferredMinutes, availability: availability, schedule: profile.schedule, calendar: calendar)
    }

    // MARK: Actions

    func update(_ change: (inout UserDocument) -> Void) {
        var next = document
        change(&next)
        guard next != document else { return }
        document = next
        persist { try services.store.save(next) }
        refresh()
        scheduleReplanning()
    }

    func checkIn(_ checkIn: DailyCheckIn) {
        if let index = checkIns.firstIndex(where: { $0.id == checkIn.id }) { checkIns[index] = checkIn } else { checkIns.append(checkIn) }
        excluded = []
        persist { try services.store.save(checkIn) }
        refresh()
    }

    /// "Something else". Remembered lightly, and never held against the technique for long.
    func replaceRecommendation() {
        guard let current = recommendation else { return }
        let dismissal = RecommendationDismissal(protocolID: current.option.protocolID, date: services.time.now)
        dismissals.append(dismissal)
        persist { try services.store.save(dismissal) }
        excluded.insert(current.option.protocolID)
        if excluded.count >= library.protocols.count - 1 || recommendations.recommend(context(excluding: excluded)).map({ excluded.contains($0.option.protocolID) }) ?? true {
            excluded = [current.option.protocolID]
        }
        refresh()
    }

    func record(_ session: CompletedSession) {
        if let index = sessions.firstIndex(where: { $0.id == session.id }) { sessions[index] = session } else { sessions.append(session) }
        excluded = []
        persist { try services.store.save(session) }
        refresh()
        scheduleReplanning()
    }

    func delete(_ session: CompletedSession) {
        sessions.removeAll { $0.id == session.id }
        persist { try services.store.deleteSession(id: session.id) }
        refresh()
    }

    func saveToHealth(_ session: CompletedSession) async {
        guard preferences.savesMindfulMinutes, session.completedSeconds >= 30 else { return }
        try? await services.health.saveMindfulSession(start: session.startedAt, end: session.endedAt, id: session.id)
    }

    // MARK: Connections

    var calendarBufferMinutes: Int { scheduling.bufferMinutes }

    func connectCalendar() async -> Bool {
        let result = await services.calendar.requestAccess()
        update { $0.preferences.usesCalendar = result == .granted }
        await synchronise()
        return result == .granted
    }

    /// What the calendar looks like to lento., for showing it. Handed to the caller and not kept here.
    func calendarEntries() async -> [CalendarEntry] {
        guard preferences.usesCalendar, services.calendar.permission == .granted, let range = calendarRange else { return [] }
        return await services.calendar.entries(in: range, excluding: preferences.excludedCalendars).sorted { ($0.start, $0.end, $0.id) < ($1.start, $1.end, $1.id) }
    }

    var calendars: [CalendarSource] { preferences.usesCalendar ? services.calendar.calendars : [] }

    func isUsed(_ calendar: CalendarSource) -> Bool { !preferences.excludedCalendars.contains(calendar.id) }

    /// Switches one calendar on or off. Plan, suggestion and reminders follow right away.
    func use(_ calendar: CalendarSource, _ isUsed: Bool) async {
        update { if isUsed { $0.preferences.excludedCalendars.remove(calendar.id) } else { $0.preferences.excludedCalendars.insert(calendar.id) } }
        availability = await loadAvailability()
        refresh()
        scheduleReplanning()
    }

    func disconnectCalendar() {
        availability = nil
        update { $0.preferences.usesCalendar = false }
    }

    func enableReminders() async -> Bool {
        let result = await services.reminders.requestAccess()
        reminderPermission = result
        update { $0.preferences.notifications.isEnabled = result == .granted }
        return result == .granted
    }

    // MARK: Data

    func exportData() throws -> Data {
        var document = document
        // Identifiers of this device's calendars are of no use anywhere else.
        document.preferences.excludedCalendars = []
        return try LentoExport(exportedAt: services.time.now, document: document, sessions: sessions, checkIns: checkIns).encoded()
    }

    /// Adds what is missing. Existing entries with the same identifier are replaced by the imported version.
    func importData(_ data: Data) throws -> Int {
        guard savesChanges else { throw CocoaError(.fileWriteNoPermission) }
        let imported = try LentoExport.decode(data)
        var document = imported.document
        // Permissions belong to this device, not to a file.
        document.preferences.usesCalendar = preferences.usesCalendar
        document.preferences.excludedCalendars = preferences.excludedCalendars
        document.preferences.savesMindfulMinutes = preferences.savesMindfulMinutes
        document.preferences.readsHealth = preferences.readsHealth
        document.preferences.notifications.isEnabled = preferences.notifications.isEnabled
        document.onboardedAt = document.onboardedAt ?? self.document.onboardedAt
        for session in imported.sessions { try services.store.save(session) }
        for checkIn in imported.checkIns { try services.store.save(checkIn) }
        try services.store.save(document)
        let state = try services.store.load()
        self.document = state.document
        sessions = state.sessions
        checkIns = state.checkIns
        refresh()
        scheduleReplanning()
        return imported.sessions.count
    }

    func deleteEverything() async throws {
        replanning?.cancel()
        try services.store.deleteEverything()
        savesChanges = true
        document = UserDocument()
        sessions = []
        checkIns = []
        dismissals = []
        availability = nil
        health = nil
        excluded = []
        storageNotice = nil
        await services.reminders.removeAll()
        refresh()
    }

    // MARK: Private

    private func loadAvailability() async -> CalendarAvailability? {
        guard preferences.usesCalendar, calendarPermission == .granted, let range = calendarRange else { return nil }
        // Without a single calendar we know nothing, which is not the same as a free week.
        guard services.calendar.calendars.contains(where: { !preferences.excludedCalendars.contains($0.id) }) else { return nil }
        return CalendarAvailability(range: range, events: await services.calendar.busyIntervals(in: range, excluding: preferences.excludedCalendars))
    }

    /// Today and the six days after it. Nothing outside of this is read.
    private var calendarRange: DateInterval? {
        let start = calendar.startOfDay(for: services.time.now)
        return calendar.date(byAdding: .day, value: 7, to: start).map { DateInterval(start: start, end: $0) }
    }

    private func planRequest(days: Int) -> SchedulingEngine.Request {
        SchedulingEngine.Request(
            firstDay: services.time.now, days: days, calendar: calendar, routine: document.routine, schedule: profile.schedule, availability: availability,
            history: sessions, quietStart: preferences.notifications.quietStart, quietEnd: preferences.notifications.quietEnd
        )
    }

    /// Several quick edits in the settings lead to one replanning.
    private func scheduleReplanning() {
        replanning?.cancel()
        replanning = Task {
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { await replanReminders() }
        }
    }

    private func replanReminders() async {
        let reminders = reminderPermission == .granted
            ? planner.plan(now: services.time.now, sessions: plan, availability: availability, preferences: preferences.notifications, schedule: profile.schedule, calendar: calendar)
            : []
        await services.reminders.replace(with: reminders)
    }

    private func persist(_ work: () throws -> Void) {
        guard savesChanges else { return }
        do { try work() } catch { storageNotice = .saveFailed }
    }
}
