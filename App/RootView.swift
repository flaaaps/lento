import LentoCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var router = router
        Group {
            if model.isOnboarded { tabs } else { OnboardingView() }
        }
        .animation(.easeInOut(duration: 0.6), value: model.isOnboarded)
        .fullScreenCover(item: $router.session) { SessionFlow(configuration: $0.configuration, app: model) }
        .sheet(isPresented: Binding(get: { router.pendingSession != nil && model.isOnboarded }, set: { if !$0 { router.pendingSession = nil } })) {
            SafetySheet { startPending() }
        }
        .preferredColorScheme(scheme)
        .onOpenURL { url in SessionLink(url: url).map { router.open($0, model: model) } }
        .task { await model.followOutsideChanges() }
        .task(id: scenePhase) { await follow(scenePhase) }
    }

    private var tabs: some View {
        @Bindable var router = router
        return TabView(selection: $router.tab) {
            Tab("Today", systemImage: "circle.circle", value: AppTab.today) { TodayView() }
            Tab("Explore", systemImage: "water.waves", value: AppTab.explore) { ExploreView() }
            Tab("Routine", systemImage: "calendar.day.timeline.left", value: AppTab.routine) { RoutineView() }
            Tab("Insights", systemImage: "chart.bar.xaxis", value: AppTab.insights) { InsightsView() }
        }
    }

    private var scheme: ColorScheme? {
        switch model.preferences.appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    private func startPending() {
        let configuration = router.pendingSession
        model.update { $0.preferences.acknowledgedSafetyVersion = model.library.safety.policyVersion }
        router.pendingSession = nil
        Task {
            // Two presentations cannot overlap, so let the sheet leave first.
            try? await Task.sleep(for: .milliseconds(450))
            router.start(configuration, model: model)
        }
    }

    private func follow(_ phase: ScenePhase) async {
        switch phase {
        case .active:
            await model.synchronise()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled { model.refresh() }
            }
        case .background: BackgroundReplanning.schedule()
        default: break
        }
    }
}

/// The safety note, shown once before the first session if onboarding was skipped.
struct SafetySheet: View {
    @Environment(AppModel.self) private var model
    var proceed: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Before you begin").font(.lentoVoice).accessibilityAddTraits(.isHeader)
                SafetyText(policy: model.library.safety)
                GentleToggle()
            }
            .padding(Spacing.gutter)
            .padding(.top, 8)
        }
        .bottomAction { Button("Got it", action: proceed).buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("safety-accept") }
        .background(.lentoBackground)
    }
}

struct SafetyText: View {
    var policy: SafetyPolicy
    var isComplete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(policy.texts.principle.localized)
            list("Not while you're doing something that needs your attention", policy.texts.notDuring)
            list("Stop when", policy.texts.stopWhen)
            Text(policy.texts.stopAdvice.localized)
            Text(policy.texts.consult.localized)
            if isComplete { Text(policy.texts.emergency.localized).foregroundStyle(.lentoCaution) }
            Text(policy.texts.notMedical.localized).font(.subheadline).foregroundStyle(.lentoSecondary)
        }
        .foregroundStyle(.lentoText)
    }

    private func list(_ title: LocalizedStringKey, _ items: [LocalizedText]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: "•").foregroundStyle(.lentoAccent).accessibilityHidden(true)
                    Text(item.localized)
                }
            }
        }
    }
}

struct GentleToggle: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Toggle(isOn: Binding(get: { model.preferences.gentleOnly }, set: { value in model.update { $0.preferences.gentleOnly = value } })) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Keep it gentle")
                Text("Only light rhythms, nothing slow or layered.").font(.subheadline).foregroundStyle(.lentoSecondary)
            }
        }
        .accessibilityIdentifier("gentle-toggle")
    }
}
