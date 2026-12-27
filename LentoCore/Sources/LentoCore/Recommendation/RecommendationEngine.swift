import Foundation

/// A deterministic, rule-based recommendation. Same context in, same session out.
///
/// Safety is applied first and removes candidates. Scores only ever rank what is left, so no score can bring a
/// blocked session back.
public struct RecommendationEngine: Sendable {
    public let protocols: [BreathworkProtocol]
    public let safety: SafetyPolicy
    public let rules: RecommendationRules
    public let paces: PaceSelector

    public init(library: ContentLibrary) {
        self.init(protocols: library.protocols, safety: library.safety, rules: library.rules)
    }

    public init(protocols: [BreathworkProtocol], safety: SafetyPolicy, rules: RecommendationRules) {
        self.protocols = protocols
        self.safety = safety
        self.rules = rules
        paces = PaceSelector(protocols: protocols, safety: safety)
    }

    /// Returns `nil` only if safety rules leave nothing to offer.
    public func recommend(_ context: RecommendationContext) -> SessionRecommendation? {
        // 1. What do we know right now?
        let situation = Situation(context, rules: rules)

        // 2. Safety and suitability. Hard constraints.
        let personal = PersonalLimits(gentleOnly: context.gentleOnly, uncomfortable: Self.uncomfortable(in: context.history), now: context.now)
        var candidates = protocols.compactMap { candidate(for: $0, context: context, situation: situation, personal: personal) }
        let remaining = candidates.filter { !context.excluding.contains($0.item.id) }
        if !remaining.isEmpty { candidates = remaining }
        guard !candidates.isEmpty else { return nil }

        // 4. to 7. Needs, feedback, time of day, repetition.
        let weights = situation.intentWeights(rules: rules, profile: context.profile)
        let ranked = candidates
            .map { ($0, score($0, weights: weights, context: context, situation: situation)) }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.item.id < $1.0.item.id }

        // 8. Pick one and say why.
        let best = ranked[0].0
        let alternatives = ranked.dropFirst().prefix(2).map(\.0.option)
        return SessionRecommendation(
            option: best.option,
            reasons: reasons(for: best, context: context, situation: situation, ranked: ranked.map(\.0)),
            alternatives: Array(alternatives),
            window: situation.window,
            signals: situation.signals(context),
            rulesVersion: rules.rulesVersion,
            safetyVersion: safety.policyVersion,
            scores: Dictionary(uniqueKeysWithValues: ranked.map { ($0.0.item.id, $0.1) })
        )
    }

    // MARK: Candidates

    struct Candidate {
        var item: BreathworkProtocol
        var pace: BreathPace
        var minutes: Int
        var adaptation: PaceSelector.Adaptation?
        var option: SessionRecommendation.Option { .init(protocolID: item.id, paceID: pace.id, minutes: minutes) }
    }

    private func candidate(for item: BreathworkProtocol, context: RecommendationContext, situation: Situation, personal: PersonalLimits) -> Candidate? {
        // Someone new never gets a technique that assumes practice.
        guard item.experience <= context.profile.experience else { return nil }
        let choice = paces.choose(for: item, history: context.history, experience: context.profile.experience, gentleOnly: context.gentleOnly, isHighStress: situation.isHighStress)
        // 3. Fit the time that is actually there.
        guard let minutes = minutes(for: item, context: context, situation: situation) else { return nil }
        guard safety.violations(protocol: item, pace: choice.pace, minutes: minutes, personal: personal).isEmpty else { return nil }
        return Candidate(item: item, pace: choice.pace, minutes: minutes, adaptation: choice.adaptation)
    }

    private func minutes(for item: BreathworkProtocol, context: RecommendationContext, situation: Situation) -> Int? {
        let wanted = min(Self.usualMinutes(context), situation.maxMinutes)
        let choices = Set(item.durations.options + (item.durations.allows(1) ? [1] : [])).filter { $0 <= situation.maxMinutes }
        return choices.min { (abs($0 - wanted), $0) < (abs($1 - wanted), $1) }
    }

    /// Learned from completed sessions once there are enough of them, otherwise what the person asked for.
    static func usualMinutes(_ context: RecommendationContext) -> Int {
        let since = context.now.addingTimeInterval(-30 * 86_400)
        let recent = context.history
            .filter { $0.outcome == .completed && $0.startedAt >= since && $0.source != .onboarding }
            .map { max(1, Int((Double($0.plannedSeconds) / 60).rounded())) }
            .sorted()
        return recent.count >= 5 ? recent[recent.count / 2] : context.profile.preferredMinutes
    }

    static func uncomfortable(in history: [CompletedSession]) -> [String: Date] {
        history.reduce(into: [:]) { result, session in
            guard session.feedback?.feelings.contains(.uncomfortable) == true else { return }
            result[session.protocolID] = max(result[session.protocolID] ?? .distantPast, session.startedAt)
        }
    }

    // MARK: Scoring

    private func score(_ candidate: Candidate, weights: [BreathCategory: Double], context: RecommendationContext, situation: Situation) -> Double {
        let total = weights.values.reduce(0, +)
        let fit = total > 0 ? weights.reduce(0) { $0 + $1.value * candidate.item.suitability(for: $1.key) } / total : 0
        let adjust = rules.adjustments
        var score = fit + feedbackScore(for: candidate.item.id, context: context)

        let gentle = candidate.item.gentlestPace != nil
        if situation.isHighStress, gentle { score += adjust.gentleWhenStressed }
        if context.profile.experience == .new, gentle { score += adjust.gentleWhenNew }
        if candidate.adaptation == .nothingSlower { score += adjust.nothingSlower }

        let window = context.now.addingTimeInterval(-Double(adjust.repeatedWindowHours) * 3600)
        let lastTwo = context.history.sorted { $0.startedAt > $1.startedAt }.prefix(2)
        if lastTwo.count == 2, lastTwo.allSatisfy({ $0.protocolID == candidate.item.id && $0.startedAt >= window }) {
            score += adjust.repeatedTwice
        }
        return (score * 10_000).rounded() / 10_000
    }

    /// Recent feedback counts more. Bounded, so that liking one technique can never drown out the situation.
    func feedbackScore(for id: String, context: RecommendationContext) -> Double {
        let adjust = rules.adjustments
        let currentPart = DayPart(TimeOfDay(date: context.now, calendar: context.calendar))
        var score = 0.0
        for session in context.history where session.protocolID == id {
            let age = context.now.timeIntervalSince(session.startedAt) / 86_400
            guard age >= 0, age <= Double(adjust.historyDays) else { continue }
            var value = session.outcome == .completed ? adjust.completed : adjust.endedEarly
            if session.outcome == .completed, DayPart(session.localTime(fallback: context.calendar)) == currentPart {
                value += adjust.preferredDayPart * 0.25
            }
            for feeling in session.feedback?.feelings ?? [] {
                switch feeling {
                case .calmer: value += adjust.calmer
                case .moreFocused: value += adjust.moreFocused
                case .aboutTheSame: value += adjust.aboutTheSame
                case .moreTense: value += adjust.moreTense
                case .uncomfortable: value += adjust.uncomfortable
                }
            }
            switch session.feedback?.again {
            case .yes: value += adjust.againYes
            case .no: value += adjust.againNo
            case .maybe, nil: break
            }
            score += value * (1 - age / Double(adjust.historyDays) * 0.75)
        }
        for dismissal in context.dismissals where dismissal.protocolID == id {
            let age = context.now.timeIntervalSince(dismissal.date) / 86_400
            if age >= 0, age <= Double(adjust.dismissalDays) { score += adjust.dismissed }
        }
        return min(adjust.maximum, max(adjust.minimum, score))
    }

    // MARK: Reasons

    private func reasons(for best: Candidate, context: RecommendationContext, situation: Situation, ranked: [Candidate]) -> [RecommendationReason] {
        var reasons: [RecommendationReason] = []
        if let minutes = situation.minutesToMeeting { reasons.append(.beforeCommitment(minutes: minutes)) }
        if situation.isHighStress { reasons.append(.highStress) }
        if let explicit = situation.checkIn?.context { reasons.append(.context(explicit)) }
        if let available = situation.checkIn?.availableMinutes, available <= 3 { reasons.append(.shortOnTime(minutes: available)) }
        if let mood = situation.checkIn?.mood, [.scattered, .restless, .tense, .low].contains(mood) { reasons.append(.mood(mood)) }
        if let energy = situation.checkIn?.energy, energy <= 2 { reasons.append(.lowEnergy) }
        if situation.isEvening { reasons.append(.evening) }
        if situation.isAfterWork { reasons.append(.afterWork) }
        if situation.isBusyDay { reasons.append(.busyDay) }
        if situation.hadShortNight { reasons.append(.shorterNight) }
        if situation.isMorning { reasons.append(.morning) }
        if feedbackScore(for: best.item.id, context: context) >= 0.12 { reasons.append(.likedBefore) }
        if let last = context.history.max(by: { $0.startedAt < $1.startedAt })?.protocolID, last != best.item.id, context.history.count >= 3 {
            reasons.append(.somethingDifferent)
        }
        let goal = context.profile.goals.max { goalFit($0, best.item) < goalFit($1, best.item) || (goalFit($0, best.item) == goalFit($1, best.item) && $0.rawValue > $1.rawValue) }
        if let goal, goalFit(goal, best.item) > 0.2 { reasons.append(.goal(goal)) }
        if context.profile.experience == .new, context.history.count < 3 { reasons.append(.simpleStart) }
        if reasons.isEmpty { reasons = [.neutral] }
        // Second place: the first reason is about the moment, and this one should not get lost further down.
        switch best.adaptation {
        case .slower: reasons.insert(.slowerPace, at: 1)
        case .lighter: reasons.insert(.lighterPace, at: 1)
        case .nothingSlower, nil: break
        }
        return reasons
    }

    private func goalFit(_ goal: UserGoal, _ item: BreathworkProtocol) -> Double {
        (rules.intentWeights.goals[goal.rawValue] ?? [:]).reduce(0) { $0 + $1.value * (item.intents[$1.key] ?? 0) }
    }
}
