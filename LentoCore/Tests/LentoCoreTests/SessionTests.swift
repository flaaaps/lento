import Foundation
import Testing
@testable import LentoCore

@Suite("Session timing")
struct TimelineTests {
    struct File: Decodable {
        struct Case: Decodable { var name, `protocol`, pace: String; var minutes: Int; var totalSeconds: Double; var positions: [Point] }
        struct Point: Decodable { var at: Double; var cycle: Int; var phase: PhaseKind; var level: Double?; var complete: Bool? }
        var cases: [Case]
    }

    @Test func matchesSharedFixtures() throws {
        for item in try JSONDecoder().decode(File.self, from: Shared.fixture("session-timelines.json")).cases {
            let pace = try #require(Shared.library[protocolID: item.protocol]?.paces.first { $0.id == item.pace })
            let timeline = SessionTimeline(pace: pace, minutes: item.minutes)
            #expect(abs(timeline.totalSeconds - item.totalSeconds) < 0.001, "\(item.name)")
            for point in item.positions {
                let position = timeline.position(at: point.at)
                #expect(position.cycle == point.cycle && position.phase.kind == point.phase, "\(item.name) at \(point.at)")
                #expect(position.isComplete == (point.complete ?? false))
                if let level = point.level { #expect(abs(timeline.breathLevel(at: point.at) - level) < 0.001, "\(item.name) level at \(point.at)") }
            }
        }
    }

    @Test func breathLevelNeverJumps() {
        for item in Shared.library.protocols {
            for pace in item.paces {
                let timeline = SessionTimeline(pace: pace, minutes: 1)
                var previous = timeline.breathLevel(at: 0)
                for step in 1...Int(timeline.totalSeconds * 60) {
                    let level = timeline.breathLevel(at: Double(step) / 60)
                    #expect(abs(level - previous) < 0.03 || !timeline.isPaced)
                    previous = level
                }
            }
        }
    }
}

@Suite("Session state machine")
struct SessionEngineTests {
    // 10 second breaths, 6 of them.
    let timeline = SessionTimeline(pace: Shared.library[protocolID: "long-exhale"]!.pace("steady"), minutes: 1)

    private func running(at start: Double = 100) -> SessionEngine {
        var engine = SessionEngine(timeline: timeline)
        engine.start(at: start - SessionEngine.leadIn)
        _ = engine.tick(at: start)
        return engine
    }

    @Test func runsFromStartToEnd() {
        var engine = SessionEngine(timeline: timeline)
        let step1 = engine.tick(at: 0)
        #expect(step1.isEmpty)
        let step2 = engine.start(at: 10)
        #expect(step2)
        #expect(engine.state == .preparing)
        #expect(abs(engine.leadInRemaining(at: 11) - 3) < 0.001)
        let step3 = engine.tick(at: 13.9)
        #expect(step3.isEmpty)
        let step4 = engine.tick(at: 14)
        #expect(step4 == [.began, .phaseStarted(timeline.phases[0])])
        let step5 = engine.tick(at: 15)
        #expect(step5.isEmpty)
        let step6 = engine.tick(at: 18.1)
        #expect(step6 == [.phaseStarted(timeline.phases[1])])
        let step7 = engine.tick(at: 74.5)
        #expect(step7 == [.completed])
        #expect(engine.state == .completed)
        #expect(engine.practisedSeconds == 60)
        let step8 = engine.tick(at: 90)
        #expect(step8.isEmpty)
    }

    @Test func secondStartIsIgnored() {
        var engine = running()
        let step9 = engine.start(at: 105)
        #expect(!step9)
        #expect(abs(engine.elapsed(at: 105) - 5) < 0.001)
    }

    @Test func irregularTicksDoNotDrift() {
        var regular = running(), irregular = running()
        for step in 0..<3500 { _ = regular.tick(at: 100 + Double(step) / 60) }
        for time in [100.2, 131.7, 131.71, 158.0] { _ = irregular.tick(at: time) }
        #expect(abs(regular.elapsed(at: 158.3) - irregular.elapsed(at: 158.3)) < 0.0001)
    }

    @Test func pauseReturnsToTheStartOfTheBreath() {
        var engine = running()
        _ = engine.tick(at: 117)
        let step10 = engine.pause(at: 117)
        #expect(step10)
        #expect(engine.elapsed(at: 500) == 10)
        let step11 = engine.resume(at: 500)
        #expect(step11)
        #expect(engine.state == .preparing)
        let step12 = engine.tick(at: 502.5)
        #expect(step12 == [.began, .phaseStarted(timeline.phases[0])])
        #expect(abs(engine.elapsed(at: 503.5) - 11) < 0.001)
        let step13 = engine.tick(at: 552.6)
        #expect(step13 == [.completed])
        #expect(abs(engine.practisedSeconds - 60) < 0.001, "The repeated part of a breath counts once")
    }

    @Test func pauseDuringLeadIn() {
        var engine = SessionEngine(timeline: timeline)
        engine.start(at: 0)
        let step14 = engine.pause(at: 1)
        #expect(step14)
        #expect(engine.elapsed(at: 60) == 0)
        let step15 = engine.resume(at: 60)
        #expect(step15)
        let step16 = engine.tick(at: 62.6)
        #expect(step16.first == .began)
    }

    @Test func interruptionNeedsAnExplicitResume() {
        var engine = running()
        let step17 = engine.interrupt(.audio, at: 112)
        #expect(step17)
        #expect(engine.state == .interrupted(.audio))
        let step18 = engine.tick(at: 300)
        #expect(step18.isEmpty)
        let step19 = engine.interrupt(.leftApp, at: 301)
        #expect(!step19)
        let step20 = engine.resume(at: 310)
        #expect(step20)
    }

    @Test func interruptionDuringPauseKeepsThePause() {
        var engine = running()
        engine.pause(at: 105)
        let step21 = engine.interrupt(.leftApp, at: 106)
        #expect(!step21)
        #expect(engine.state == .paused)
    }

    @Test func endingEarlyKeepsTheRealTime() {
        var engine = running()
        let step22 = engine.cancel(at: 123)
        #expect(step22)
        #expect(engine.state == .cancelled)
        #expect(abs(engine.practisedSeconds - 23) < 0.001)
        let step23 = engine.cancel(at: 124)
        #expect(!step23)
        let step24 = engine.resume(at: 124)
        #expect(!step24)
    }

    @Test func longGapAnnouncesOnlyTheCurrentPhase() {
        var engine = running()
        let step25 = engine.tick(at: 145.5)
        #expect(step25 == [.phaseStarted(timeline.phases[1])])
    }

    @Test func linksSurviveARoundTrip() {
        let link = SessionLink(protocolID: "long-exhale", paceID: "light", minutes: 5, source: .routine)
        #expect(SessionLink(url: link.url) == link)
        #expect(SessionLink(url: URL(string: "https://example.com/session")!) == nil)
        #expect(SessionLink(url: URL(string: "lento://session?minutes=abc")!)?.minutes == nil)
    }
}
