import Foundation
import LentoCore
import Observation
import UIKit

/// Connects the session engine to the outside: clock, sound, haptics, app lifecycle.
///
/// The engine decides what happens. This class asks it often enough, passes events on, and publishes only what
/// text on screen needs. The orb reads the engine directly for every frame.
@Observable
final class SessionModel {
    let item: BreathworkProtocol
    let pace: BreathPace
    let configuration: SessionConfiguration

    private(set) var state: SessionState = .idle
    private(set) var phase: BreathworkPhase?
    private(set) var remaining: Int
    private(set) var result: CompletedSession?
    var guidance: GuidancePreferences { didSet { if guidance != oldValue { applyGuidance() } } }

    @ObservationIgnored private(set) var engine: SessionEngine
    @ObservationIgnored private let app: AppModel
    @ObservationIgnored private let sessionID = UUID()
    @ObservationIgnored private var startedAt: Date?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var stressBefore: Int?

    private var time: any TimeSource { app.services.time }
    private var outputs: [any GuidanceOutput] { [app.services.audio, app.services.haptics] }

    init?(configuration: SessionConfiguration, app: AppModel) {
        guard let item = app.library[protocolID: configuration.protocolID] else { return nil }
        let pace = item.pace(configuration.paceID)
        // The last check before anything starts, whatever path led here.
        let personal = PersonalLimits(gentleOnly: app.preferences.gentleOnly, now: app.services.time.now)
        guard app.library.safety.allowsManualStart(protocol: item, pace: pace, minutes: configuration.minutes, personal: personal) else { return nil }
        self.item = item
        self.pace = pace
        self.configuration = configuration
        self.app = app
        guidance = app.preferences.guidance
        let timeline = SessionTimeline(pace: pace, minutes: configuration.minutes)
        engine = SessionEngine(timeline: timeline)
        remaining = Int(timeline.totalSeconds.rounded(.up))
    }

    // MARK: Reading, for each frame

    var clock: Double { time.monotonic }
    func breathLevel(secondsAgo: Double) -> Double { engine.timeline.breathLevel(at: engine.elapsed(at: clock) - secondsAgo) }

    var progress: Double { 1 - Double(remaining) / max(1, engine.timeline.totalSeconds) }

    // MARK: Control

    func start() async {
        guard state == .idle else { return }
        app.services.audio.onInterruption = { [weak self] in self?.interrupt(.audio) }
        for output in outputs { await output.prepare(guidance) }
        guard engine.start(at: clock) else { return }
        startedAt = time.now
        stressBefore = app.currentCheckIn.flatMap { time.now.timeIntervalSince($0.date) < 1800 ? $0.stress : nil }
        publish()
        run()
    }

    func pause() {
        guard engine.pause(at: clock) else { return }
        stopLoop()
    }

    func resume() {
        guard engine.resume(at: clock) else { return }
        outputs.forEach { $0.resume() }
        publish()
        run()
    }

    func interrupt(_ reason: InterruptionReason) {
        guard engine.interrupt(reason, at: clock) else { return }
        stopLoop()
    }

    /// Without sound the system suspends us, so the session waits. With sound it carries on behind the lock screen.
    func appDidEnterBackground() {
        if !guidance.usesAudio { interrupt(.leftApp) }
    }

    func end() {
        guard engine.cancel(at: clock) else { return }
        stopLoop()
        outputs.forEach { $0.shutDown() }
        save(outcome: .endedEarly)
    }

    /// What an answer about the rhythm will change, before it is saved.
    func adaptation(after feedback: SessionFeedback) -> PaceSelector.Adaptation? {
        guard var session = result, feedback.pace != nil else { return nil }
        session.feedback = feedback
        return app.pace(for: item, including: session).adaptation
    }

    func give(_ feedback: SessionFeedback) {
        guard var session = result, !feedback.isEmpty else { return }
        session.feedback = feedback
        result = session
        app.record(session)
    }

    /// Called when the player disappears, no matter how.
    func tearDown() {
        end()
        loop?.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
        app.services.audio.onInterruption = nil
        if state != .completed { outputs.forEach { $0.shutDown() } }
    }

    // MARK: Private

    private func run() {
        UIApplication.shared.isIdleTimerDisabled = true
        loop?.cancel()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.step() else { return }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }

    /// One look at the clock. Returns whether to keep going.
    private func step() -> Bool {
        for event in engine.tick(at: clock) {
            switch event {
            case .began: break
            case .phaseStarted(let next):
                phase = next
                outputs.forEach { $0.phase(next) }
            case .completed:
                outputs.forEach { $0.finish() }
                save(outcome: .completed)
            }
        }
        publish()
        if !engine.state.isActive { UIApplication.shared.isIdleTimerDisabled = false }
        return engine.state.isActive
    }

    private func stopLoop() {
        loop?.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
        outputs.forEach { $0.hush() }
        publish()
    }

    /// Assigns only what changed, so text does not redraw with every tick.
    private func publish() {
        if state != engine.state { state = engine.state }
        let seconds = Int(engine.remaining(at: clock).rounded(.up))
        if remaining != seconds { remaining = seconds }
    }

    private func applyGuidance() {
        app.update { $0.preferences.guidance = guidance }
        Task { for output in outputs { await output.prepare(guidance) } }
    }

    private func save(outcome: SessionOutcome) {
        guard result == nil, let startedAt else { return }
        let practised = Int(engine.practisedSeconds.rounded())
        // Opened and closed right away is not a session worth remembering.
        guard outcome == .completed || practised >= 10 else { return }
        let session = CompletedSession(
            id: sessionID, protocolID: item.id, protocolVersion: item.version, paceID: pace.id, plannedSeconds: Int(engine.timeline.totalSeconds.rounded()),
            completedSeconds: practised, startedAt: startedAt, endedAt: max(time.now, startedAt.addingTimeInterval(1)), timeZone: time.calendar.timeZone.identifier,
            outcome: outcome, source: configuration.source, stressBefore: stressBefore
        )
        result = session
        app.record(session)
        Task { await app.saveToHealth(session) }
    }
}
