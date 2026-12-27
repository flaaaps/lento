import Foundation
import LentoCore
import Testing
@testable import Lento

@Suite("Running session") struct SessionModelTests {
    private func start(_ app: TestApp, minutes: Int = 1) async throws -> SessionModel {
        let model = try #require(SessionModel(configuration: SessionConfiguration(protocolID: "small-pause", paceID: "steady", minutes: minutes, source: .library), app: app.model))
        await model.start()
        return model
    }

    /// Moves time in small steps, so every phase is seen.
    private func run(_ app: TestApp, seconds: Double, until condition: () -> Bool = { false }) async {
        for _ in 0..<Int(seconds) {
            if condition() { return }
            app.time.advance(1)
            try? await Task.sleep(for: .milliseconds(45))
        }
    }

    @Test func completesAndIsRemembered() async throws {
        let app = try TestApp()
        app.model.checkIn(DailyCheckIn(date: app.time.now, stress: 4))
        let model = try await start(app)
        await run(app, seconds: 80) { model.state == .completed }
        #expect(await eventually { model.state == .completed })
        let saved = try #require(app.model.sessions.first)
        #expect(saved.outcome == .completed)
        #expect(saved.stressBefore == 4)
        #expect(saved.completedSeconds == saved.plannedSeconds)
        #expect(app.guide.phases.starts(with: [.inhale, .exhale]))
        #expect(app.guide.finished == 1)

        model.give(SessionFeedback(feelings: [.calmer], recordedAt: app.time.now))
        #expect(app.model.sessions.count == 1)
        #expect(try app.store.load().sessions.first?.feedback?.feelings == [.calmer])
    }

    @Test func waitsWhenLeavingTheApp() async throws {
        let app = try TestApp()
        let model = try await start(app)
        await run(app, seconds: 12)
        #expect(model.state == .running)
        model.appDidEnterBackground()
        #expect(model.state == .interrupted(.leftApp))
        let left = model.remaining
        app.time.advance(3600)
        model.resume()
        #expect(await eventually { model.state.isActive })
        #expect(model.remaining >= left, "An hour away costs nothing")
        model.tearDown()
    }

    @Test func soundKeepsItGoingInTheBackground() async throws {
        let app = try TestApp()
        app.model.update { $0.preferences.guidance.tones = true }
        let model = try await start(app)
        await run(app, seconds: 8)
        model.appDidEnterBackground()
        #expect(model.state == .running)
        app.guide.onInterruption?()
        #expect(model.state == .interrupted(.audio), "A phone call pauses")
        model.tearDown()
    }

    @Test func aGlanceIsNotASession() async throws {
        let app = try TestApp()
        let model = try await start(app)
        await run(app, seconds: 6)
        model.end()
        #expect(app.model.sessions.isEmpty)
    }

    @Test func endingEarlyIsKeptWithoutJudgement() async throws {
        let app = try TestApp()
        let model = try await start(app)
        await run(app, seconds: 30)
        model.end()
        model.tearDown()
        #expect(app.model.sessions.count == 1)
        #expect(app.model.sessions.first?.outcome == .endedEarly)
        #expect((10..<30).contains(app.model.sessions[0].completedSeconds))
    }

    @Test func tooFastChangesTheNextSession() async throws {
        let app = try TestApp()
        let item = try #require(app.model.library[protocolID: "small-pause"])
        let nextPace = { app.model.pace(for: item).pace.id }
        #expect(app.model.profile.experience == .new && nextPace() == "light")
        let model = try #require(SessionModel(configuration: SessionConfiguration(protocolID: "small-pause", paceID: "light", minutes: 1, source: .library), app: app.model))
        await model.start()
        await run(app, seconds: 25)
        model.end()
        let answer = SessionFeedback(pace: .tooFast, recordedAt: app.time.now)
        #expect(model.adaptation(after: answer) == .slower)
        #expect(nextPace() == "light", "Nothing changes before the answer is saved")
        model.give(answer)
        #expect(nextPace() == "steady")
        let link = SessionLink(protocolID: "small-pause", minutes: 1, source: .quickPause)
        #expect(Router.resolve(link, model: app.model)?.paceID == "steady", "Shortcuts and the routine follow too")
    }

    @Test func mindfulMinutesOnlyWhenWanted() async throws {
        let app = try TestApp()
        let session = app.session()
        await app.model.saveToHealth(session)
        #expect(app.health.saved.isEmpty)
        app.model.update { $0.preferences.savesMindfulMinutes = true }
        await app.model.saveToHealth(session)
        #expect(app.health.saved == [session.id])
    }

    @Test func forbiddenConfigurationsDoNotStart() throws {
        let app = try TestApp()
        #expect(SessionModel(configuration: SessionConfiguration(protocolID: "nonsense", paceID: "steady", minutes: 1, source: .library), app: app.model) == nil)
        #expect(SessionModel(configuration: SessionConfiguration(protocolID: "small-pause", paceID: "steady", minutes: 500, source: .library), app: app.model) == nil)
    }
}
