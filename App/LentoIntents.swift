import AppIntents
import LentoCore

/// Shortcuts only name what they want. The router and the safety policy decide what actually starts.
struct StartSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a breathing session"
    static let description = IntentDescription("Opens lento. and begins the session that fits right now.")
    static let supportedModes: IntentModes = .foreground

    @MainActor func perform() async throws -> some IntentResult {
        AppLaunch.shared.open(SessionLink(source: .shortcut))
        return .result()
    }
}

struct QuickPauseIntent: AppIntent {
    static let title: LocalizedStringResource = "Take a short break"
    static let description = IntentDescription("Begins a light pause of the length you choose.")
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "Minutes", default: 3, inclusiveRange: (1, 5)) var minutes: Int

    @MainActor func perform() async throws -> some IntentResult {
        AppLaunch.shared.open(SessionLink(protocolID: "small-pause", minutes: minutes, source: .shortcut))
        return .result()
    }
}

struct EveningRoutineIntent: AppIntent {
    static let title: LocalizedStringResource = "Start my evening routine"
    static let description = IntentDescription("Begins the evening session from your routine.")
    static let supportedModes: IntentModes = .foreground

    @MainActor func perform() async throws -> some IntentResult {
        let slot = AppLaunch.shared.model?.document.routine.slots.first { $0.moment == .evening && $0.isEnabled }
        AppLaunch.shared.open(SessionLink(protocolID: slot?.protocolID ?? "long-exhale", minutes: slot?.minutes, source: .shortcut))
        return .result()
    }
}

struct LentoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartSessionIntent(), phrases: ["Start a breathing session with \(.applicationName)", "Breathe with \(.applicationName)"], shortTitle: "Start a session", systemImageName: "circle.circle")
        AppShortcut(intent: QuickPauseIntent(), phrases: ["Take a break with \(.applicationName)", "Take a three-minute break with \(.applicationName)"], shortTitle: "Short break", systemImageName: "pause.circle")
        AppShortcut(intent: EveningRoutineIntent(), phrases: ["Start my evening routine with \(.applicationName)"], shortTitle: "Evening routine", systemImageName: "moon")
    }
}

extension AppLaunch {
    func open(_ link: SessionLink) {
        guard let model else { return }
        router.open(link, model: model)
    }
}
