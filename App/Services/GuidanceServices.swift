import AVFoundation
import CoreHaptics
import LentoCore

/// Something that accompanies a session without a screen.
protocol GuidanceOutput: AnyObject {
    func prepare(_ preferences: GuidancePreferences) async
    func phase(_ phase: BreathworkPhase)
    /// Falls silent quickly, but never abruptly.
    func hush()
    func resume()
    func finish()
    func shutDown()
}

/// Reports things outside the app that should pause a session.
protocol AudioInterruptions: AnyObject { var onInterruption: (() -> Void)? { get set } }

final class AudioGuide: GuidanceOutput, AudioInterruptions {
    var onInterruption: (() -> Void)?

    private let engine = AVAudioEngine()
    private let tonePlayer = AVAudioPlayerNode()
    private let ambiencePlayer = AVAudioPlayerNode()
    private let speech = AVSpeechSynthesizer()
    private let format = AVAudioFormat(standardFormatWithSampleRate: SoundSynth.sampleRate, channels: 1)!
    private var tones: [SoundSynth.Cue: AVAudioPCMBuffer] = [:]
    private var preferences = GuidancePreferences()
    private var isAttached = false
    private var isActive = false
    private var fade: Task<Void, Never>?
    private var observers: [Task<Void, Never>] = []

    func prepare(_ preferences: GuidancePreferences) async {
        let previous = self.preferences
        self.preferences = preferences
        guard preferences.usesAudio else {
            if isActive { shutDown() }
            return
        }
        if isActive, previous.ambient == preferences.ambient { return }
        await start()
    }

    private func start() async {
        do {
            let session = AVAudioSession.sharedInstance()
            // Mixing keeps someone's own music playing. Playback keeps guidance going with the screen locked.
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            attachNodes()
            if tones.isEmpty {
                let samples = await Task.detached(priority: .userInitiated) { SoundSynth.Cue.allCases.map { ($0, SoundSynth.tone($0)) } }.value
                for (cue, values) in samples { tones[cue] = buffer(values) }
            }
            ambiencePlayer.stop()
            if preferences.ambient != .none {
                let shore = preferences.ambient == .shore
                let samples = await Task.detached(priority: .userInitiated) { SoundSynth.ambience(shore: shore) }.value
                loopAmbience(samples)
            }
            if !engine.isRunning { try engine.start() }
            tonePlayer.play()
            ambiencePlayer.volume = 0
            if preferences.ambient != .none {
                ambiencePlayer.play()
                fadeAmbience(to: 1, seconds: 3)
            }
            isActive = true
            observe()
        } catch {
            // Sound is optional. The session continues with visual and haptic guidance.
            shutDown()
        }
    }

    func phase(_ phase: BreathworkPhase) {
        guard isActive else { return }
        if preferences.tones {
            switch phase.kind {
            case .inhale: play(.inhale)
            case .topUp: play(.topUp)
            case .exhale: play(.exhale)
            case .open: play(.attention)
            case .hold: break
            }
        }
        if preferences.voice { speak(Copy.spoken(phase)) }
    }

    func hush() {
        speech.stopSpeaking(at: .word)
        fadeAmbience(to: 0, seconds: 0.6)
    }

    func resume() {
        guard isActive else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning { try? engine.start() }
        tonePlayer.play()
        if preferences.ambient != .none {
            ambiencePlayer.play()
            fadeAmbience(to: 1, seconds: 2)
        }
    }

    func finish() {
        guard isActive else { return }
        if preferences.tones || preferences.voice { play(.end) }
        fadeAmbience(to: 0, seconds: 3)
        Task {
            try? await Task.sleep(for: .seconds(4))
            shutDown()
        }
    }

    func shutDown() {
        guard isActive || engine.isRunning else { return }
        isActive = false
        fade?.cancel()
        observers.forEach { $0.cancel() }
        observers = []
        speech.stopSpeaking(at: .immediate)
        tonePlayer.stop()
        ambiencePlayer.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func loopAmbience(_ samples: [Float]) {
        if let loop = buffer(samples) { ambiencePlayer.scheduleBuffer(loop, at: nil, options: .loops, completionHandler: nil) }
    }

    private func attachNodes() {
        guard !isAttached else { return }
        isAttached = true
        engine.attach(tonePlayer)
        engine.attach(ambiencePlayer)
        engine.connect(tonePlayer, to: engine.mainMixerNode, format: format)
        engine.connect(ambiencePlayer, to: engine.mainMixerNode, format: format)
    }

    private func play(_ cue: SoundSynth.Cue) {
        guard engine.isRunning, let buffer = tones[cue] else { return }
        tonePlayer.scheduleBuffer(buffer, at: nil, options: .interruptsAtLoop)
        if !tonePlayer.isPlaying { tonePlayer.play() }
    }

    private func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: Copy.language == .de ? "de-DE" : "en-GB")
        utterance.rate = 0.42
        utterance.pitchMultiplier = 0.95
        utterance.volume = 0.7
        speech.speak(utterance)
    }

    private func buffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)), let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: samples.count) }
        return buffer
    }

    private func fadeAmbience(to target: Float, seconds: Double) {
        fade?.cancel()
        let start = ambiencePlayer.volume
        fade = Task {
            for step in 1...30 {
                try? await Task.sleep(for: .seconds(seconds / 30))
                if Task.isCancelled { return }
                ambiencePlayer.volume = start + (target - start) * Float(step) / 30
            }
        }
    }

    private func observe() {
        guard observers.isEmpty else { return }
        observers.append(Task { [weak self] in
            let began = NotificationCenter.default.notifications(named: AVAudioSession.interruptionNotification)
                .map { $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue }
            for await isBeginning in began where isBeginning { self?.onInterruption?() }
        })
        observers.append(Task { [weak self] in
            // Headphones pulled out: pause instead of speaking to the whole room.
            let unplugged = NotificationCenter.default.notifications(named: AVAudioSession.routeChangeNotification)
                .map { $0.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue }
            for await isUnplugged in unplugged where isUnplugged { self?.onInterruption?() }
        })
    }
}

/// Makes the breath felt: growing on the way in, fading on the way out.
final class HapticGuide: GuidanceOutput {
    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?
    private var isEnabled = false

    static var isSupported: Bool { CHHapticEngine.capabilitiesForHardware().supportsHaptics }

    func prepare(_ preferences: GuidancePreferences) async {
        isEnabled = preferences.haptics && Self.isSupported
        guard isEnabled else { return stopPlayer() }
        if engine == nil {
            engine = try? CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            engine?.playsHapticsOnly = true
            engine?.resetHandler = { @Sendable [weak self] in Task { @MainActor in try? await self?.engine?.start() } }
        }
        try? await engine?.start()
    }

    func phase(_ phase: BreathworkPhase) {
        guard isEnabled, let engine else { return }
        stopPlayer()
        guard let pattern = try? Self.pattern(for: phase), let player = try? engine.makePlayer(with: pattern) else { return }
        self.player = player
        try? engine.start()
        try? player.start(atTime: CHHapticTimeImmediate)
    }

    static func pattern(for phase: BreathworkPhase) throws -> CHHapticPattern {
        let length = phase.seconds
        func ramp(_ from: Float, _ to: Float, until end: Double) -> CHHapticParameterCurve {
            CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
                .init(relativeTime: 0, value: from), .init(relativeTime: end * 0.5, value: (from + to) / 2), .init(relativeTime: end, value: to),
            ], relativeTime: 0)
        }
        func hum(_ intensity: Float, _ sharpness: Float, _ duration: Double) -> CHHapticEvent {
            CHHapticEvent(eventType: .hapticContinuous, parameters: [.init(parameterID: .hapticIntensity, value: intensity), .init(parameterID: .hapticSharpness, value: sharpness)], relativeTime: 0, duration: duration)
        }
        switch phase.kind {
        case .inhale: return try CHHapticPattern(events: [hum(0.55, 0.15, length)], parameterCurves: [ramp(0.15, 1, until: length)])
        case .topUp: return try CHHapticPattern(events: [hum(0.65, 0.3, length)], parameterCurves: [ramp(0.6, 1, until: length)])
        case .exhale: return try CHHapticPattern(events: [hum(0.45, 0.05, length * 0.85)], parameterCurves: [ramp(0.9, 0, until: length * 0.85)])
        case .hold, .open:
            return try CHHapticPattern(events: [CHHapticEvent(eventType: .hapticTransient, parameters: [.init(parameterID: .hapticIntensity, value: 0.4), .init(parameterID: .hapticSharpness, value: 0.1)], relativeTime: 0)], parameters: [])
        }
    }

    func hush() { stopPlayer() }
    func resume() {}

    func finish() {
        stopPlayer()
        phase(BreathworkPhase(kind: .open, seconds: 1))
    }

    func shutDown() {
        stopPlayer()
        engine?.stop()
    }

    private func stopPlayer() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
    }
}
