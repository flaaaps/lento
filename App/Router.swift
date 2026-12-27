import LentoCore
import Observation
import SwiftUI

enum AppTab: Hashable { case today, explore, routine, insights }

struct SessionLaunch: Identifiable, Hashable {
    let id = UUID()
    var configuration: SessionConfiguration
}

/// Where the app is. Deep links, reminders and shortcuts all end up here.
@Observable
final class Router {
    var tab: AppTab = .today
    var session: SessionLaunch?
    /// Waits until the person has seen the safety note once.
    var pendingSession: SessionConfiguration?

    /// Turns a link into a session that is allowed right now. Anything unknown falls back to the recommendation.
    func open(_ link: SessionLink, model: AppModel) {
        guard session == nil else { return }
        start(Self.resolve(link, model: model), model: model)
    }

    func start(_ configuration: SessionConfiguration?, model: AppModel) {
        guard let configuration, session == nil else { return }
        if model.hasAcknowledgedSafety { session = SessionLaunch(configuration: configuration) } else { pendingSession = configuration }
    }

    static func resolve(_ link: SessionLink, model: AppModel) -> SessionConfiguration? {
        let fallback = model.recommendation?.option
        let gentle = model.preferences.gentleOnly
        guard let id = link.protocolID ?? fallback?.protocolID, let item = model.library[protocolID: id] ?? fallback.flatMap({ model.library[protocolID: $0.protocolID] }) else { return nil }
        let paces = model.library.safety.availablePaces(for: item, gentleOnly: gentle)
        guard let first = paces.first else {
            return fallback.map { SessionConfiguration(protocolID: $0.protocolID, paceID: $0.paceID, minutes: $0.minutes, source: link.source) }
        }
        let recommendedPace = fallback?.protocolID == item.id ? fallback?.paceID : nil
        let pace = paces.first { $0.id == link.paceID } ?? paces.first { $0.id == recommendedPace } ?? paces.first { $0.id == model.pace(for: item).pace.id } ?? first
        let wanted = link.minutes ?? (fallback?.protocolID == item.id ? fallback?.minutes : nil) ?? item.durations.default
        let minutes = min(item.durations.customMax, max(item.durations.customMin, wanted))
        return SessionConfiguration(protocolID: item.id, paceID: pace.id, minutes: minutes, source: link.source)
    }
}
