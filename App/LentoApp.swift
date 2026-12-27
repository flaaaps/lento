import LentoCore
import SwiftUI
import UserNotifications

@main
struct LentoApp: App {
    @State private var launch = AppLaunch.shared

    init() {
        // Large titles speak in the same voice as the rest and line up with the content.
        let paragraph = NSMutableParagraphStyle()
        paragraph.firstLineHeadIndent = Spacing.gutter - 16
        paragraph.headIndent = Spacing.gutter - 16
        let base = UIFont.systemFont(ofSize: 32, weight: .regular)
        let rounded = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 32) } ?? base
        UINavigationBar.appearance().largeTitleTextAttributes = [
            .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: rounded), .foregroundColor: UIColor(Color.token(.text)), .paragraphStyle: paragraph,
        ]
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let model = launch.model { RootView().environment(model).environment(launch.router) } else { ContentFailureView() }
            }
            .environment(\.isStill, launch.isStill)
            .tint(.lentoAccent)
        }
        .backgroundTask(.appRefresh(AppLaunch.replanTask)) { await AppLaunch.shared.replanInBackground() }
    }
}

/// Builds the app once. App Intents and the background task reach the same instance.
@Observable
final class AppLaunch {
    static let shared = AppLaunch()
    nonisolated static let replanTask = "app.studypilot.lento.replan"

    let model: AppModel?
    let router = Router()
    let isStill: Bool
    @ObservationIgnored private let reminderDelegate = ReminderDelegate()

    private init() {
        let options = LaunchOptions()
        isStill = options.isStill
        guard let library = Self.loadContent() else {
            model = nil
            return
        }
        var notice: StorageNotice?
        let store: any LentoStore
        do { store = try options.makeStore(library: library) } catch {
            // Never delete a database we could not open. Run without it and say so.
            store = InMemoryStore()
            notice = .temporary
        }
        let model = AppModel(library: library, services: options.makeServices(store: store), notice: notice)
        self.model = model
        reminderDelegate.snoozeMinutes = { model.preferences.notifications.snoozeMinutes }
        reminderDelegate.open = { [router] url in SessionLink(url: url).map { router.open($0, model: model) } }
        UNUserNotificationCenter.current().delegate = reminderDelegate
    }

    /// Opportunistic. If iOS never runs it, the plan made when the app was last open still covers a week.
    func replanInBackground() async {
        await model?.synchronise()
        BackgroundReplanning.schedule()
    }

    private static func loadContent() -> ContentLibrary? {
        try? ContentLibrary.load { name in
            guard let url = Bundle.main.url(forResource: name, withExtension: nil) else { throw CocoaError(.fileNoSuchFile) }
            return try Data(contentsOf: url)
        }
    }
}

/// Without reviewed content there is nothing safe to show, so the app says so instead of improvising.
private struct ContentFailureView: View {
    var body: some View {
        VStack(spacing: 20) {
            LentoMark().frame(width: 96)
            Text("lento. couldn't load its sessions.").font(.lentoVoiceSmall)
            Text("Reinstalling the app usually fixes this. Your data stays on this device until you delete the app.").foregroundStyle(.lentoOnStageSecondary)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.lentoOnStage)
        .padding(Spacing.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(StageBackground().ignoresSafeArea())
    }
}
