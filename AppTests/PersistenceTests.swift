import Foundation
import LentoCore
import SwiftData
import Testing
@testable import Lento

@Suite("Database") struct PersistenceTests {
    private func temporaryURL() -> URL { URL.temporaryDirectory.appending(path: "lento-\(UUID().uuidString).store") }

    /// Writes a raw record the way another app version could have left it.
    private func plant(_ url: URL, key: String, kind: String, version: Int, payload: String) throws {
        let container = try ModelContainer(for: Schema(versionedSchema: LentoSchemaV1.self), configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
        let context = ModelContext(container)
        context.insert(StoredRecord(key: key, kind: kind, date: .now, version: version, payload: Data(payload.utf8)))
        try context.save()
    }

    @Test func survivesReopening() throws {
        let url = temporaryURL()
        let app = try TestApp()
        var session = app.session()
        do {
            let store = try SwiftDataStore(url: url)
            var document = UserDocument()
            document.profile.name = "Kim"
            document.routine = UserRoutine(slots: [RoutineSlot(moment: .evening, days: .workdays, time: TimeOfDay(21, 30))])
            try store.save(document)
            try store.save(session)
            session.feedback = SessionFeedback(feelings: [.calmer], recordedAt: app.time.now)
            try store.save(session)
            try store.save(DailyCheckIn(date: app.time.now, stress: 4))
            try store.save(RecommendationDismissal(protocolID: "resonance", date: app.time.now))
        }
        let state = try SwiftDataStore(url: url).load()
        #expect(state.document.profile.name == "Kim")
        #expect(state.document.routine.slots.first?.time == TimeOfDay(21, 30))
        #expect(state.sessions == [session], "Saving twice replaces, it does not duplicate")
        #expect(state.checkIns.first?.stress == 4)
        #expect(state.dismissals.count == 1)
        #expect(state.unreadable == 0)
    }

    @Test func olderDocumentIsFilledWithDefaults() throws {
        let url = temporaryURL()
        try plant(url, key: "document:current", kind: "document", version: 1, payload: #"{"profile":{"name":"Kim"}}"#)
        let document = try SwiftDataStore(url: url).load().document
        #expect(document.profile.name == "Kim")
        #expect(document.preferences == UserPreferences())
    }

    @Test func damagedEntriesAreCountedAndKept() throws {
        let url = temporaryURL()
        try plant(url, key: "session:broken", kind: "session", version: 1, payload: "not json")
        let store = try SwiftDataStore(url: url)
        #expect(try store.load().unreadable == 1)
        try store.save(try TestApp().session())
        let state = try SwiftDataStore(url: url).load()
        #expect(state.unreadable == 1)
        #expect(state.sessions.count == 1)
    }

    @Test func documentFromNewerVersionIsNeverOverwritten() throws {
        let url = temporaryURL()
        try plant(url, key: "document:current", kind: "document", version: 99, payload: #"{"profile":{"name":"Future"}}"#)
        let store = try SwiftDataStore(url: url)
        #expect(throws: StorageError.newerVersion(99)) { try store.load() }

        let app = try TestApp(store: store)
        #expect(app.model.storageNotice == .temporary)
        app.model.update { $0.profile.name = "Overwritten" }
        app.model.record(app.session())
        #expect(throws: StorageError.newerVersion(99), "The stored document has to be the one from the newer version") { try SwiftDataStore(url: url).load() }
    }

    @Test func deletingEverythingLeavesNothing() async throws {
        let url = temporaryURL()
        let app = try TestApp(store: try SwiftDataStore(url: url))
        app.model.update { $0.onboardedAt = app.time.now; $0.profile.name = "Kim" }
        app.model.record(app.session())
        app.model.checkIn(DailyCheckIn(date: app.time.now, stress: 3))
        _ = await app.model.enableReminders()
        try await app.model.deleteEverything()
        #expect(!app.model.isOnboarded)
        #expect(app.model.sessions.isEmpty && app.model.checkIns.isEmpty)
        #expect(app.reminders.pending.isEmpty)
        let state = try SwiftDataStore(url: url).load()
        #expect(state.document == UserDocument() && state.sessions.isEmpty && state.checkIns.isEmpty && state.dismissals.isEmpty)
    }
}
