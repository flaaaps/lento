import Foundation

/// Finds the rhythm of a technique that suits someone, based on what they said about earlier rhythms.
///
/// Only an answer about the rhythm itself can slow it down. Many sessions, or sessions that felt good, never do.
/// Every choice stays within the released rhythms and the safety policy.
public struct PaceSelector: Sendable {
    public enum Adaptation: Hashable, Sendable {
        /// An earlier rhythm was too fast, this one is slower.
        case slower
        /// An earlier rhythm was too slow, this one is quicker and lighter.
        case lighter
        /// An earlier rhythm was too fast, and there is nothing slower to offer for this technique.
        case nothingSlower
    }

    public struct Choice: Hashable, Sendable {
        public var pace: BreathPace
        public var adaptation: Adaptation?
    }

    let protocols: [BreathworkProtocol]
    let safety: SafetyPolicy

    public init(protocols: [BreathworkProtocol], safety: SafetyPolicy) {
        self.protocols = protocols
        self.safety = safety
    }

    public func choose(for item: BreathworkProtocol, history: [CompletedSession], experience: ExperienceLevel, gentleOnly: Bool, isHighStress: Bool = false) -> Choice {
        let last = history.filter { $0.protocolID == item.id }.max { $0.startedAt < $1.startedAt }
        let feltWorse = last?.feedback.map { !$0.feelings.isDisjoint(with: [.moreTense, .uncomfortable]) } ?? false
        let startsLight = gentleOnly || isHighStress || experience == .new || feltWorse
        let usual = (startsLight ? item.gentlestPace : nil) ?? item.pace(nil)

        var allowed = safety.availablePaces(for: item, gentleOnly: gentleOnly)
        if isHighStress, allowed.contains(where: \.gentle) { allowed.removeAll { !$0.gentle } }
        guard let usualRate = usual.breathsPerMinute, !allowed.isEmpty, let answer = answer(for: item, in: history) else { return Choice(pace: usual) }

        switch answer.comfort {
        case .comfortable:
            guard answer.isAboutThisTechnique, !feltWorse, let same = allowed.first(where: { $0.id == answer.paceID }) else { return Choice(pace: usual) }
            return Choice(pace: same)
        case .tooFast:
            if usualRate < answer.rate, allowed.contains(usual) { return Choice(pace: usual, adaptation: .slower) }
            let byRate = allowed.sorted { ($0.breathsPerMinute ?? 0) < ($1.breathsPerMinute ?? 0) }
            // One step at a time: the quickest of the slower ones.
            if let slower = byRate.last(where: { ($0.breathsPerMinute ?? .infinity) < answer.rate }) { return Choice(pace: slower, adaptation: .slower) }
            return Choice(pace: byRate[0], adaptation: .nothingSlower)
        case .tooSlow:
            if usualRate > answer.rate, allowed.contains(usual) { return Choice(pace: usual, adaptation: .lighter) }
            let byRate = allowed.sorted { ($0.breathsPerMinute ?? 0) < ($1.breathsPerMinute ?? 0) }
            if let lighter = byRate.first(where: { ($0.breathsPerMinute ?? 0) > answer.rate }) { return Choice(pace: lighter, adaptation: .lighter) }
            return Choice(pace: byRate[byRate.count - 1])
        }
    }

    private struct Answer {
        var comfort: PaceComfort
        var rate: Double
        var paceID: String
        var isAboutThisTechnique: Bool
    }

    /// What someone said about this technique counts first. Without that, their latest answer about any rhythm does.
    private func answer(for item: BreathworkProtocol, in history: [CompletedSession]) -> Answer? {
        let rated = history.filter { $0.feedback?.pace != nil }.sorted { $0.startedAt > $1.startedAt }
        for session in [rated.first { $0.protocolID == item.id }, rated.first].compactMap(\.self) {
            guard let comfort = session.feedback?.pace, let technique = protocols.first(where: { $0.id == session.protocolID }),
                  let pace = technique.paces.first(where: { $0.id == session.paceID }), let rate = pace.breathsPerMinute else { continue }
            // After an unpleasant session the rhythm is not what should be adjusted.
            if session.feedback?.feelings.contains(.uncomfortable) == true { return nil }
            return Answer(comfort: comfort, rate: rate, paceID: pace.id, isAboutThisTechnique: session.protocolID == item.id)
        }
        return nil
    }
}
