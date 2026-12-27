import Foundation
import Testing
@testable import LentoCore

@Suite("Insights")
struct InsightTests {
    let engine = InsightEngine()
    let now = date("2026-12-29T20:00:00+01:00")
    private func evening(_ daysAgo: Int) -> Date { date("2026-12-29T19:30:00+01:00").addingTimeInterval(-Double(daysAgo) * 86_400) }

    private func summary(_ history: [CompletedSession], checkIns: [DailyCheckIn] = [], range: InsightRange = .month) -> InsightSummary {
        engine.summary(range: range, now: now, history: history, checkIns: checkIns, calendar: calendar())
    }

    @Test func emptyHistoryIsFine() {
        for range in InsightRange.allCases {
            let result = summary([], range: range)
            #expect(result.sessionCount == 0 && result.insights.isEmpty && result.practice.isEmpty)
        }
    }

    @Test func fewSessionsProduceNoClaims() { #expect(summary((0..<7).map { session("long-exhale", at: evening($0)) }).insights.isEmpty) }

    @Test func recognisesHabits() {
        let result = summary((0..<9).map { session("long-exhale", at: evening($0)) })
        #expect(result.insights.contains(.favouriteTime(.evening, share: 1)))
        #expect(result.insights.contains(.usualLength(minutes: 3)))
        #expect(result.minutes == 27 && result.activeDays == 9)
    }

    @Test func comparisonNeedsTwoRatedTechniques() {
        let liked = (0..<6).map { session("long-exhale", at: evening($0), pace: .comfortable) }
        #expect(!summary(liked + (6..<9).map { session("even-breath", at: evening($0)) }).insights.contains { if case .comfortableTechnique = $0 { true } else { false } })
        let other = (6..<12).map { session("even-breath", at: evening($0), pace: $0 < 8 ? .comfortable : .tooSlow) }
        #expect(summary(liked + other).insights.contains(.comfortableTechnique(protocolID: "long-exhale", comfortable: 6, rated: 6)))
    }

    @Test func stressAveragesPerDayAndSkipsMissing() {
        let entries = [DailyCheckIn(date: evening(1), stress: 2), DailyCheckIn(date: evening(1), stress: 4), DailyCheckIn(date: evening(3), energy: 1)]
        let result = summary([], checkIns: entries, range: .week)
        #expect(result.stress.map(\.value) == [3])
    }

    @Test func feelingsAfterStressKeepUnwelcomeResults() {
        let result = summary([session("long-exhale", at: evening(1), feelings: [.calmer], stressBefore: 5), session("long-exhale", at: evening(2), feelings: [.moreTense], stressBefore: 4), session("long-exhale", at: evening(3), feelings: [.calmer], stressBefore: 1)])
        #expect(result.feelingsAfterStress == [.calmer: 1, .moreTense: 1] && result.ratedAfterStress == 2)
    }

    @Test func rangesDoNotLeak() {
        let history = [session("long-exhale", at: evening(2)), session("long-exhale", at: evening(20)), session("long-exhale", at: evening(200))]
        #expect(summary(history, range: .week).sessionCount == 1)
        #expect(summary(history, range: .month).sessionCount == 2)
        #expect(summary(history, range: .all).sessionCount == 3 && summary(history, range: .all).usesMonths)
    }

    @Test func timeOfDayFollowsWhereTheSessionHappened() {
        let abroad = session("long-exhale", at: date("2026-12-28T07:30:00-05:00"), zone: "America/New_York")
        #expect(summary([abroad]).dayParts == [.morning: 1])
    }
}

@Suite("Storage format")
struct StorageTests {
    @Test func documentSurvivesARoundTrip() throws {
        var document = UserDocument()
        document.profile.goals = [.focus, .lessStress]
        document.profile.schedule.workdays = [.monday, .saturday]
        document.preferences.notifications.quietStart = TimeOfDay(21, 5)
        document.routine = UserRoutine(slots: [RoutineSlot(moment: .evening, days: .custom([.friday, .monday]), time: TimeOfDay(21))])
        document.onboardedAt = date("2026-12-27T10:00:00+01:00")
        let data = try LentoCoding.encoder().encode(document)
        #expect(try LentoCoding.document(from: data, version: 1) == document)
    }

    @Test func olderDataIsFilledWithDefaults() throws {
        let old = Data(#"{"profile":{"name":"Mia","schedule":{"wake":"06:15"}},"preferences":{"gentleOnly":true}}"#.utf8)
        let document = try LentoCoding.document(from: old, version: 1)
        #expect(document.profile.name == "Mia" && document.profile.schedule.wake == TimeOfDay(6, 15))
        #expect(document.profile.schedule.bed == TimeOfDay(23) && document.preferences.gentleOnly && document.preferences.notifications.maxPerDay == 2)
    }

    @Test func newerAndBrokenDataIsRefused() {
        #expect(throws: StorageError.newerVersion(2)) { try LentoCoding.document(from: Data("{}".utf8), version: 2) }
        #expect(throws: StorageError.unreadable) { try LentoCoding.document(from: Data("nope".utf8), version: 1) }
        #expect(throws: StorageError.unreadable) { try LentoCoding.document(from: Data(#"{"profile":{"schedule":{"wake":"25:99"}}}"#.utf8), version: 1) }
    }

    /// The example other platforms build against. `LENTO_WRITE_FIXTURES=1 swift test` writes it again after a deliberate change.
    @Test func exampleExportMatchesTheFixture() throws {
        let start = date("2026-12-29T20:30:00Z")
        func id(_ number: Int) -> UUID { UUID(uuidString: "00000000-0000-4000-8000-00000000000\(number)")! }
        var document = UserDocument()
        document.onboardedAt = start
        document.profile.name = "Kim"
        document.profile.goals = [.switchOff]
        document.profile.stressFrequency = .sometimes
        document.profile.stressfulParts = [.evening]
        document.profile.schedule.breaks = [TimeOfDay(12, 30)]
        document.preferences.acknowledgedSafetyVersion = 1
        document.preferences.notifications.pausedUntil = start
        document.routine = UserRoutine(slots: [
            RoutineSlot(id: id(1), moment: .evening, days: .workdays, time: TimeOfDay(21, 30), minutes: 5, protocolID: "long-exhale"),
            RoutineSlot(id: id(2), moment: .pause, days: .custom([.saturday, .sunday]), time: TimeOfDay(11)),
        ])
        var done = session("long-exhale", at: start, feelings: [.calmer], pace: .comfortable, again: .yes, stressBefore: 4)
        done.id = id(3)
        let export = LentoExport(exportedAt: start, document: document, sessions: [done], checkIns: [DailyCheckIn(id: id(4), date: start, stress: 4, energy: 2, mood: .tense, availableMinutes: 5, context: .afterWork)])
        if ProcessInfo.processInfo.environment["LENTO_WRITE_FIXTURES"] != nil { try export.encoded().write(to: Shared.root.appending(path: "fixtures/export.json")) }
        #expect(try LentoExport.decode(Shared.fixture("export.json")) == export)
    }

    @Test func exportRoundTripAndRejection() throws {
        let start = date("2026-12-28T19:00:00+01:00")
        let export = LentoExport(exportedAt: start, document: UserDocument(), sessions: [session("long-exhale", at: start, feelings: [.calmer], pace: .comfortable)], checkIns: [DailyCheckIn(date: start, stress: 3)])
        #expect(try LentoExport.decode(export.encoded()) == export)
        #expect(throws: StorageError.notALentoExport) { try LentoExport.decode(Data(#"{"format":"other","version":1}"#.utf8)) }
        #expect(throws: StorageError.newerVersion(7)) { try LentoExport.decode(Data(#"{"format":"lento.export","version":7}"#.utf8)) }
    }

    @Test func checkInValuesAreClamped() { #expect(DailyCheckIn(date: .now, stress: 9, energy: -1).stress == 5) }

    @Test @MainActor func inMemoryStoreUpserts() {
        let store = InMemoryStore()
        var item = session("long-exhale", at: .now)
        store.save(item)
        item.feedback = SessionFeedback(feelings: [.calmer], recordedAt: .now)
        store.save(item)
        #expect(store.state.sessions == [item])
        store.deleteEverything()
        #expect(store.load().sessions.isEmpty)
    }
}
