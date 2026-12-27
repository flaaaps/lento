import LentoCore
import SwiftUI

struct SessionPlayerView: View {
    let model: SessionModel
    var end: () -> Void

    @State private var showsControls = true
    @State private var showsSound = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Leaving must always be possible at a glance: the close button dims but never disappears.
    private var isImmersive: Bool { !showsControls && model.state == .running && !voiceOver }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Spacer(minLength: 12)
            breath.frame(maxWidth: 420).padding(.horizontal, typeSize.isAccessibilitySize ? 64 : 16)
            Spacer(minLength: 12)
            words.frame(minHeight: 128, alignment: .top)
            Spacer(minLength: 12)
            controls.opacity(isImmersive ? 0 : 1).allowsHitTesting(!isImmersive)
        }
        .padding(.horizontal, Spacing.gutter)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .onTapGesture { withAnimation(.easeInOut(duration: 0.4)) { showsControls.toggle() } }
        .task(id: "\(showsControls)-\(model.state == .running)") {
            guard showsControls, model.state == .running else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled, !showsSound { withAnimation(.easeInOut(duration: 1.2)) { showsControls = false } }
        }
        .sheet(isPresented: $showsSound) { GuidanceSheet(guidance: Bindable(model).guidance).presentationDetents([.medium, .large]) }
        .foregroundStyle(.lentoOnStage)
    }

    private var topBar: some View {
        HStack {
            Button(action: end) { Image(systemName: "xmark").font(.body.weight(.medium)).frame(width: 44, height: 44) }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel(Text("End session"))
                .accessibilityIdentifier("end-session")
                .opacity(isImmersive ? 0.5 : 1)
            Spacer()
            Text(Copy.clock(Double(model.remaining)))
                .font(.body.monospacedDigit())
                .foregroundStyle(.lentoOnStageSecondary)
                .accessibilityLabel(Text("Time left"))
                .accessibilityValue(Duration.seconds(model.remaining).formatted(.units(width: .wide)))
                .opacity(isImmersive ? 0 : 1)
            Spacer()
            Button { showsSound = true } label: { Image(systemName: "waveform").font(.body.weight(.medium)).frame(width: 44, height: 44) }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel(Text("Sound and haptics"))
                .accessibilityIdentifier("session-sound")
                .opacity(isImmersive ? 0 : 1)
                .allowsHitTesting(!isImmersive)
        }
        .padding(.top, 8)
    }

    private var breath: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 / 10 : 1 / 60, paused: !model.state.isActive)) { _ in
            let tint = OrbTint.tint(for: model.item)
            if reduceMotion {
                StillBreath(level: model.breathLevel(secondsAgo: 0), tint: tint)
            } else if model.engine.timeline.isPaced {
                BreathOrb(level: { model.breathLevel(secondsAgo: $0) }, time: model.clock, tint: tint)
            } else {
                // Nothing to follow: the orb floats without suggesting a rhythm.
                BreathOrb(level: { _ in 0.42 }, time: model.clock * 1.6, tint: tint)
            }
        }
        .opacity(model.state.isWaiting ? 0.45 : 1)
        .animation(.easeInOut(duration: 0.6), value: model.state.isWaiting)
    }

    @ViewBuilder private var words: some View {
        VStack(spacing: 12) {
            Text(headline)
                .font(isOpenCue ? .lentoVoice : .lentoPhase)
                .multilineTextAlignment(.center)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.35), value: headline)
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityIdentifier("session-phase")
            if let detail {
                Text(detail).font(.body).foregroundStyle(.lentoOnStageSecondary).multilineTextAlignment(.center)
            }
        }
        .onChange(of: headline) { _, text in
            // Spoken guidance already says it. Otherwise VoiceOver does.
            if voiceOver, !model.guidance.voice { AccessibilityNotification.Announcement(text).post() }
        }
    }

    private var isOpenCue: Bool { model.state == .running && model.phase?.cue != nil }

    private var headline: String {
        switch model.state {
        case .idle, .preparing: String(localized: "Get comfortable")
        case .running, .completed: model.phase.map(Copy.spoken) ?? ""
        case .paused, .cancelled: String(localized: "Paused")
        case .interrupted: String(localized: "We waited for you")
        }
    }

    private var detail: String? {
        switch model.state {
        case .preparing: String(localized: "Breathe the way you do. We'll begin in a moment.")
        case .interrupted(.leftApp): String(localized: "Sessions pause when you leave the app. With sound on, they keep going.")
        case .interrupted(.audio): String(localized: "Something else needed your attention.")
        case .paused: String(localized: "Continue whenever you're ready.")
        default: nil
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            Button(action: toggle) {
                Label(model.state.isWaiting ? "Continue" : "Pause", systemImage: model.state.isWaiting ? "play.fill" : "pause.fill")
                    .font(.headline)
                    .padding(.horizontal, 28)
                    .frame(minHeight: 54)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .capsule)
            .disabled(model.state == .idle || model.state.isFinished)
            .accessibilityIdentifier("session-pause")
            Text(verbatim: safetyLine)
                .font(.footnote)
                .foregroundStyle(.lentoOnStageSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var safetyLine: String { String(localized: "Dizzy or short of breath? Stop and breathe normally.") }

    private func toggle() {
        if model.state.isWaiting { model.resume() } else { model.pause() }
        showsControls = true
    }
}

/// Every kind of guidance can be switched on its own.
struct GuidanceSheet: View {
    @Binding var guidance: GuidancePreferences
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            LentoForm { GuidanceControls(guidance: $guidance) }
                .scrollContentBackground(.hidden)
                .navigationTitle("Sound and haptics")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct GuidanceControls: View {
    @Binding var guidance: GuidancePreferences

    var body: some View {
        Section {
            Toggle("Spoken guidance", isOn: $guidance.voice)
            Toggle("Soft tones", isOn: $guidance.tones)
            Picker("Background sound", selection: $guidance.ambient) {
                ForEach(AmbientSound.allCases, id: \.self) { Text(Copy.ambient($0)).tag($0) }
            }
        } footer: {
            Text("With any sound on, a session continues when you lock the screen.")
        }
        Section {
            Toggle("Haptics", isOn: $guidance.haptics).disabled(!HapticGuide.isSupported)
        } footer: {
            Text(HapticGuide.isSupported ? "Feel the breath with your eyes closed. Works while the screen is on." : "This device doesn't support haptics.")
        }
    }
}
