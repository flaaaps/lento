import LentoCore
import SwiftUI

/// One session from the first breath to the optional look back. Shown above everything else.
struct SessionFlow: View {
    @State private var model: SessionModel?
    @State private var isDone = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    private let onFinish: () -> Void

    init(configuration: SessionConfiguration, app: AppModel, onFinish: @escaping () -> Void = {}) {
        _model = State(initialValue: SessionModel(configuration: configuration, app: app))
        self.onFinish = onFinish
    }

    var body: some View {
        ZStack {
            StageBackground().ignoresSafeArea()
            if let model {
                if isDone {
                    ReflectionView(model: model, close: close).transition(.opacity)
                } else {
                    SessionPlayerView(model: model) { finishOrClose(model) }.transition(.opacity)
                }
            } else {
                unavailable
            }
        }
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.8), value: isDone)
        .task { await model?.start() }
        .onChange(of: model?.state) { _, state in if state == .completed { isDone = true } }
        .onChange(of: scenePhase) { _, phase in if phase == .background { model?.appDidEnterBackground() } }
        .onDisappear { model?.tearDown() }
        .statusBarHidden(model != nil && !isDone)
    }

    private func finishOrClose(_ model: SessionModel) {
        model.end()
        if model.result == nil { close() } else { isDone = true }
    }

    private func close() {
        dismiss()
        onFinish()
    }

    private var unavailable: some View {
        VStack(spacing: 24) {
            Text("This session isn't available right now.").font(.lentoVoiceSmall).multilineTextAlignment(.center)
            Text("It may not match your settings. You can choose another one in Explore.").foregroundStyle(.lentoOnStageSecondary).multilineTextAlignment(.center)
            Button("Close", action: close).buttonStyle(PrimaryButtonStyle(ground: .stage, fillsWidth: false))
        }
        .foregroundStyle(.lentoOnStage)
        .padding(Spacing.gutter)
    }
}

/// Forest with a little depth, used wherever a session is or could begin.
struct StageBackground: View {
    /// Top to bottom. Text on it is checked against every one of them.
    static let shades = [Swatch(hex: 0x21362D), Brand.forest, Swatch(hex: 0x121E1A)]
    static let bottom = shades[2].color

    var body: some View {
        LinearGradient(colors: Self.shades.map(\.color), startPoint: .top, endPoint: .bottom)
    }
}
