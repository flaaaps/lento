import Foundation

public enum PhaseKind: String, Codable, Sendable, CaseIterable {
    case inhale
    /// A small second inhale on top of the first.
    case topUp
    case exhale
    /// Not used by any released protocol. The safety policy caps it at zero seconds.
    case hold
    /// Unpaced attention. The breath is observed, not guided.
    case open
}

public struct BreathworkPhase: Codable, Hashable, Sendable {
    public var kind: PhaseKind
    public var seconds: Double
    public var cue: LocalizedText?

    public init(kind: PhaseKind, seconds: Double, cue: LocalizedText? = nil) {
        self.kind = kind
        self.seconds = seconds
        self.cue = cue
    }
}

/// One comfort variant of a protocol.
public struct BreathPace: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var gentle: Bool
    public var name: LocalizedText
    public var phases: [BreathworkPhase]

    public init(id: String, gentle: Bool, name: LocalizedText, phases: [BreathworkPhase]) {
        self.id = id
        self.gentle = gentle
        self.name = name
        self.phases = phases
    }

    public var cycleSeconds: Double { phases.reduce(0) { $0 + $1.seconds } }

    public var breathsPerMinute: Double? {
        guard phases.contains(where: { $0.kind == .inhale }), cycleSeconds > 0 else { return nil }
        return 60 / cycleSeconds
    }

    public func seconds(of kinds: Set<PhaseKind>) -> Double {
        phases.filter { kinds.contains($0.kind) }.reduce(0) { $0 + $1.seconds }
    }
}

public enum BreathCategory: String, Codable, Sendable, CaseIterable, Identifiable {
    case quickBreak, relax, focus, unwind, evening, dailyBalance, awareness
    public var id: String { rawValue }
}

public enum GuidanceStyle: String, Codable, Sendable { case paced, open }

public enum ExperienceLevel: String, Codable, Sendable, CaseIterable, Comparable {
    case new, some, regular

    public static func < (lhs: Self, rhs: Self) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

public enum ReviewStatus: String, Codable, Sendable, CaseIterable, Comparable {
    /// Not usable in the app.
    case draft
    /// Compared with the published abstracts. No qualified expert has signed it off.
    case sourceChecked
    /// Signed off by a qualified expert. Required before a public release.
    case expertReviewed

    public static func < (lhs: Self, rhs: Self) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

public enum EvidenceLevel: String, Codable, Sendable, CaseIterable {
    /// Many controlled studies exist. This describes how much was studied, not how well it works.
    case wellStudied
    case promising
    case limited
}

public enum SafetyRestriction: String, Codable, Sendable, CaseIterable {
    case comfortFirst = "comfort-first"
    case stopIfUnwell = "stop-if-unwell"
    case notWhenGentle = "not-when-gentle"
}

public struct SessionDurations: Codable, Hashable, Sendable {
    public var options: [Int]
    public var `default`: Int
    public var customMin: Int
    public var customMax: Int

    public func allows(_ minutes: Int) -> Bool { (customMin...customMax).contains(minutes) }
}

public struct ScienceNote: Codable, Hashable, Sendable {
    public struct Reference: Codable, Hashable, Sendable {
        public var source: String
        public var relation: LocalizedText
    }

    /// Evidence for the general technique.
    public var techniqueLevel: EvidenceLevel
    /// Evidence for the exact pace and duration offered in the app.
    public var doseLevel: EvidenceLevel
    public var rationale: LocalizedText
    public var studied: LocalizedText
    public var confidence: LocalizedText
    public var limits: LocalizedText
    public var references: [Reference]
}

public struct ReviewRecord: Codable, Hashable, Sendable {
    public var status: ReviewStatus
    public var lastReviewed: String
}

public struct BreathworkProtocol: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var version: Int
    public var style: GuidanceStyle
    public var experience: ExperienceLevel
    public var name: LocalizedText
    public var summary: LocalizedText
    public var intention: LocalizedText
    public var howTo: [LocalizedText]
    /// The first category is the primary one.
    public var categories: [BreathCategory]
    public var defaultPace: String
    public var paces: [BreathPace]
    public var durations: SessionDurations
    /// How well the protocol suits each need, from 0 to 1. An editorial judgement, not a study result.
    public var intents: [String: Double]
    public var restrictions: [SafetyRestriction]
    public var science: ScienceNote
    public var review: ReviewRecord

    public func pace(_ id: String?) -> BreathPace {
        paces.first { $0.id == id } ?? paces.first { $0.id == defaultPace } ?? paces[0]
    }

    public func suitability(for category: BreathCategory) -> Double { intents[category.rawValue] ?? 0 }

    public var gentlestPace: BreathPace? {
        paces.filter(\.gentle).max { ($0.breathsPerMinute ?? .infinity) < ($1.breathsPerMinute ?? .infinity) }
    }
}
