import Foundation
import LentoCore
import Testing
@testable import Lento

@Suite("App model") struct AppModelTests {
    @Test func checkInChangesTheRecommendation() throws {
        let app = try TestApp()
        app.model.checkIn(DailyCheckIn(date: app.time.now, stress: 5))
        #expect(app.model.recommendation?.reasons.first == .highStress)
        #expect(app.model.currentCheckIn?.stress == 5)
        app.time.advance(12 * 3600)
        #expect(app.model.currentCheckIn == nil, "A check-in from this morning says nothing about tonight")
    }

    @Test func somethingElseAlwaysOffersSomethingDifferent() throws {
        let app = try TestApp()
        for _ in 0..<20 {
            let before = try #require(app.model.recommendation?.option.protocolID)
            app.model.replaceRecommendation()
            #expect(try #require(app.model.recommendation?.option.protocolID) != before)
        }
    }

    @Test func exportCanBeImportedElsewhere() throws {
        let source = try TestApp()
        source.model.update { $0.profile.name = "Kim"; $0.onboardedAt = source.time.now; $0.preferences.usesCalendar = true; $0.preferences.notifications.isEnabled = true }
        source.model.record(source.session(feelings: [.calmer]))
        source.model.checkIn(DailyCheckIn(date: source.time.now, stress: 2))
        let file = try source.model.exportData()

        let target = try TestApp()
        let own = target.session("even-breath")
        target.model.record(own)
        #expect(try target.model.importData(file) == 1)
        #expect(target.model.profile.name == "Kim")
        #expect(target.model.sessions.count == 2, "What was already there stays")
        #expect(!target.model.preferences.usesCalendar, "Permissions belong to the device")
        #expect(!target.model.preferences.notifications.isEnabled)
        #expect(try target.model.importData(file) == 1)
        #expect(target.model.sessions.count == 2, "Importing twice does not duplicate")
    }

    @Test func foreignFilesChangeNothing() throws {
        let app = try TestApp()
        app.model.update { $0.profile.name = "Kim" }
        for text in ["", "{}", "[1,2]", #"{"format":"other","version":1}"#] {
            #expect(throws: (any Error).self) { try app.model.importData(Data(text.utf8)) }
        }
        #expect(app.model.profile.name == "Kim")
    }

    @Test func refusedCalendarLeavesTheRoutineWorking() async throws {
        let app = try TestApp(allowsCalendar: false)
        app.model.update { $0.routine = RoutineSuggester.suggest(for: $0.profile) }
        let before = app.model.plan
        #expect(!before.isEmpty)
        #expect(await app.model.connectCalendar() == false)
        #expect(!app.model.preferences.usesCalendar)
        #expect(app.model.calendarPermission == .denied)
        #expect(app.model.plan == before)
    }

    @Test func connectedCalendarIsUsedAndForgotten() async throws {
        let app = try TestApp()
        #expect(await app.model.connectCalendar())
        #expect(app.model.availability?.busy.isEmpty == false)
        app.model.disconnectCalendar()
        #expect(app.model.availability == nil)
        #expect(app.model.nextGap == nil)
    }

    @Test func whatIsShownIsWhatIsUsed() async throws {
        let app = try TestApp()
        #expect(await app.model.calendarEntries().isEmpty, "Nothing before someone connects the calendar")
        #expect(await app.model.connectCalendar())
        let entries = await app.model.calendarEntries()
        let counted = entries.filter { $0.treatment == .counts }
        #expect(!counted.isEmpty && counted.count < entries.count)
        #expect(counted.map { DateInterval(start: $0.start, end: $0.end) } == app.model.availability?.busy.map { DateInterval(start: $0.start, end: $0.end) })
        #expect(entries.allSatisfy { ($0.treatment == .counts) == (Copy.ignored($0.treatment) == nil) }, "Whatever is ignored says why")
        app.model.disconnectCalendar()
        #expect(await app.model.calendarEntries().isEmpty)
    }

    @Test func calendarsCanBeSwitchedOff() async throws {
        let app = try TestApp()
        #expect(app.model.calendars.isEmpty)
        #expect(await app.model.connectCalendar())
        let calendars = app.model.calendars
        #expect(calendars.count == 3 && calendars.allSatisfy(app.model.isUsed), "Everything counts until someone says otherwise")
        let team = try #require(calendars.first { $0.name == "Team" })
        let before = try #require(app.model.availability)

        await app.model.use(team, false)
        let entries = await app.model.calendarEntries()
        #expect(!entries.isEmpty && !entries.contains { $0.calendarName == "Team" })
        #expect(try #require(app.model.availability).busy.count < before.busy.count)
        #expect(try app.store.load().document.preferences.excludedCalendars == [team.id], "Remembered for the next launch")
        #expect(!String(decoding: try app.model.exportData(), as: UTF8.self).contains(team.id), "Means nothing on another device")

        // The choice belongs to this device and survives an import.
        _ = try app.model.importData(TestApp().model.exportData())
        #expect(!app.model.isUsed(team))

        for calendar in calendars { await app.model.use(calendar, false) }
        #expect(app.model.availability == nil, "Knowing nothing is not the same as being free")
        #expect(app.model.recommendation?.signals.contains(.calendar) == false)
        for calendar in calendars { await app.model.use(calendar, true) }
        #expect(app.model.availability == before)
    }

    @Test func calendarTitlesStayOutOfTheData() async throws {
        let app = try TestApp()
        app.model.update { $0.routine = RoutineSuggester.suggest(for: $0.profile) }
        #expect(await app.model.connectCalendar())
        let titles = await app.model.calendarEntries().map(\.title)
        #expect(!titles.isEmpty)
        let export = String(decoding: try app.model.exportData(), as: UTF8.self)
        #expect(!titles.contains { export.contains($0) })
    }

    @Test func permissionsWithdrawnInSettingsAreRespected() async throws {
        let calendar = RevocableCalendar()
        let app = try TestApp(calendar: calendar)
        app.model.update { $0.routine = RoutineSuggester.suggest(for: $0.profile) }
        #expect(await app.model.connectCalendar())
        #expect(app.model.availability != nil)
        _ = await app.model.enableReminders()
        calendar.permission = .denied
        app.reminders.revoke()
        await app.model.synchronise()
        #expect(app.model.availability == nil)
        #expect(await app.model.calendarEntries().isEmpty)
        #expect(app.reminders.pending.isEmpty)
        #expect(!app.model.plan.isEmpty, "The routine goes on without either")
    }

    @Test func remindersFollowThePlanAndStayDiscreet() async throws {
        let app = try TestApp()
        app.model.update { $0.routine = RoutineSuggester.suggest(for: $0.profile); $0.preferences.notifications.quietStart = TimeOfDay(23) }
        #expect(await app.model.enableReminders())
        await app.model.synchronise()
        #expect(!app.reminders.pending.isEmpty)
        let words = ["stress", "anxi", "angst", "health", "gesund", "heart", "herz", "sleep", "schlaf", "tense", "angespannt", "mood", "stimmung"]
        for reminder in app.reminders.pending {
            #expect(reminder.date > app.time.now)
            for variant in 0..<6 {
                var copy = reminder
                copy.textVariant = variant
                let text = Copy.reminder(copy).lowercased()
                #expect(!words.contains { text.contains($0) }, "\(text)")
            }
        }
        app.model.update { $0.preferences.notifications.isEnabled = false }
        await app.model.synchronise()
        #expect(app.reminders.pending.isEmpty)
    }
}

@Suite("Links") struct RouterTests {
    @Test func resolvesToSomethingAllowed() throws {
        let app = try TestApp()
        let exact = try #require(Router.resolve(SessionLink(protocolID: "long-exhale", minutes: 5, source: .routine), model: app.model))
        #expect(exact.protocolID == "long-exhale" && exact.minutes == 5)
        let unknown = try #require(Router.resolve(SessionLink(protocolID: "nonsense", minutes: 3, source: .shortcut), model: app.model))
        #expect(app.model.library[protocolID: unknown.protocolID] != nil)
        let huge = try #require(Router.resolve(SessionLink(protocolID: "long-exhale", minutes: 9_000, source: .shortcut), model: app.model))
        #expect(huge.minutes <= app.model.library.safety.limits.maxSessionMinutes)
    }

    @Test func gentleModeHoldsForEveryLink() throws {
        let app = try TestApp()
        app.model.update { $0.preferences.gentleOnly = true }
        for item in app.model.library.protocols {
            for pace in item.paces {
                let resolved = try #require(Router.resolve(SessionLink(protocolID: item.id, paceID: pace.id, minutes: 3, source: .shortcut), model: app.model))
                let target = try #require(app.model.library[protocolID: resolved.protocolID])
                #expect(app.model.library.safety.isAllowedInGentleMode(target, pace: target.pace(resolved.paceID)))
                #expect(SessionModel(configuration: resolved, app: app.model) != nil)
            }
        }
    }

    @Test func safetyNoteComesFirst() throws {
        let app = try TestApp()
        let router = Router()
        router.open(SessionLink(protocolID: "small-pause", minutes: 1, source: .quickPause), model: app.model)
        #expect(router.session == nil && router.pendingSession != nil)
        app.model.update { $0.preferences.acknowledgedSafetyVersion = app.model.library.safety.policyVersion }
        router.pendingSession = nil
        router.open(SessionLink(protocolID: "small-pause", minutes: 1, source: .quickPause), model: app.model)
        #expect(router.session != nil)
    }
}
