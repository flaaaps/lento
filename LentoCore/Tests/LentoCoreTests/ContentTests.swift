import Foundation
import Testing
@testable import LentoCore

@Suite("Content and evidence")
struct ContentTests {
    let library = Shared.library

    @Test func everythingShippedIsValid() {
        #expect(library.issues.isEmpty)
        #expect(library.protocols.count == 7)
        #expect(library.articles.count == 9)
    }

    @Test func everyProtocolHasEvidenceWithLimits() {
        for item in library.protocols {
            #expect(!item.science.references.isEmpty)
            for reference in item.science.references {
                let source = library[sourceID: reference.source]
                #expect(source != nil)
                #expect(source?.limitations.isComplete == true)
                #expect(source?.url.scheme == "https")
            }
        }
    }

    @Test func contradictingStudiesAreIncluded() {
        #expect(library.sources.filter { $0.stance == .critical }.count >= 3)
    }

    @Test func everyNeedHasSomethingForBeginners() {
        for category in BreathCategory.allCases {
            #expect(library.protocols.contains { $0.categories.contains(category) && $0.experience == .new }, "\(category)")
        }
    }

    /// Fails on purpose until experts signed off. Run with LENTO_RELEASE_GATE=1 before a public release.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["LENTO_RELEASE_GATE"] == "1"))
    func clearedForPublicRelease() { #expect(library.isClearedForPublicRelease, "Expert review is still missing") }

    @Test func reportsMissingExpertReviewHonestly() { #expect(!library.isClearedForPublicRelease) }

    @Test func damagedEntryIsDroppedAndReported() throws {
        let library = try ContentLibrary.load { name in
            guard name == "protocols.json" else { return try Shared.content(name) }
            var json = try JSONSerialization.jsonObject(with: Shared.content(name)) as! [String: Any]
            var items = json["protocols"] as! [[String: Any]]
            items[0]["paces"] = "broken"
            json["protocols"] = items
            return try JSONSerialization.data(withJSONObject: json)
        }
        #expect(library.protocols.count == 6)
        #expect(library.issues == [ContentIssue(entry: "small-pause", problem: "could not be decoded")])
    }

    @Test func unreviewedOrUnsafeEntriesNeverLoad() throws {
        let library = try ContentLibrary.load { name in
            guard name == "protocols.json" else { return try Shared.content(name) }
            var json = try JSONSerialization.jsonObject(with: Shared.content(name)) as! [String: Any]
            var items = json["protocols"] as! [[String: Any]]
            items[0]["review"] = ["status": "draft", "lastReviewed": "2026-12-27"]
            var paces = items[1]["paces"] as! [[String: Any]]
            paces[0]["phases"] = [["kind": "inhale", "seconds": 4], ["kind": "hold", "seconds": 7], ["kind": "exhale", "seconds": 8]]
            items[1]["paces"] = paces
            json["protocols"] = items
            return try JSONSerialization.data(withJSONObject: json)
        }
        #expect(library[protocolID: "small-pause"] == nil)
        #expect(library[protocolID: "even-breath"] == nil)
    }

    @Test func missingAndNewerFilesThrow() {
        #expect(throws: ContentError.self) { try ContentLibrary.load { _ in throw CocoaError(.fileNoSuchFile) } }
        #expect(throws: ContentError.unsupportedSchema(file: "safety-policy.json", version: 99)) {
            try ContentLibrary.load { _ in Data(#"{"schemaVersion": 99}"#.utf8) }
        }
    }

    @Test func citations() {
        #expect(library[sourceID: "fincham-2023-meta"]?.shortCitation == "Fincham et al., 2023")
        #expect(library[sourceID: "ley-1988"]?.shortCitation == "Ley, 1988")
        #expect(library[sourceID: "nhs-breathing"]?.shortCitation == "National Health Service (NHS), 2026")
    }
}

@Suite("Safety rules")
struct SafetyTests {
    let library = Shared.library
    var policy: SafetyPolicy { library.safety }
    let now = date("2026-12-29T12:00:00+01:00")

    private func pace(_ phases: [(PhaseKind, Double)]) -> BreathPace {
        BreathPace(id: "test", gentle: true, name: LocalizedText(en: "x", de: "x"), phases: phases.map { BreathworkPhase(kind: $0.0, seconds: $0.1) })
    }

    @Test func noReleasedPaceContainsABreathHold() {
        for item in library.protocols { for pace in item.paces { #expect(!pace.phases.contains { $0.kind == .hold }) } }
    }

    @Test func extremePatternsAreBlocked() {
        #expect(policy.violations(pace: pace([(.inhale, 4), (.hold, 7), (.exhale, 8)])).contains(.holdTooLong))
        #expect(policy.violations(pace: pace([(.inhale, 1), (.exhale, 1)])).isSuperset(of: [.tooFast, .inhaleOutOfRange]))
        #expect(policy.violations(pace: pace([(.inhale, 8), (.exhale, 8)])).isSuperset(of: [.tooSlow, .inhaleOutOfRange]))
        #expect(policy.violations(pace: pace([(.inhale, 3), (.exhale, 7)])) == [.ratioTooSteep])
    }

    @Test func gentleModeOnlyAllowsGentlePaces() {
        let sigh = library[protocolID: "soft-sigh"]!, exhale = library[protocolID: "long-exhale"]!
        #expect(policy.availablePaces(for: sigh, gentleOnly: true).isEmpty)
        #expect(policy.availablePaces(for: exhale, gentleOnly: true).map(\.id) == ["light"])
    }

    @Test func gentlePacesMeetTheGentleLimit() {
        for item in library.protocols where !item.restrictions.contains(.notWhenGentle) {
            for pace in item.paces where pace.gentle { #expect(policy.isAllowedInGentleMode(item, pace: pace), "\(item.id) \(pace.id)") }
        }
    }

    @Test func uncomfortableTechniqueRestsButStaysAvailableByChoice() {
        let item = library[protocolID: "long-exhale"]!, pace = item.pace(nil)
        let recent = PersonalLimits(uncomfortable: [item.id: now.addingTimeInterval(-86_400)], now: now)
        #expect(policy.violations(protocol: item, pace: pace, minutes: 5, personal: recent) == [.recentlyUncomfortable])
        #expect(policy.allowsManualStart(protocol: item, pace: pace, minutes: 5, personal: recent))
        let old = PersonalLimits(uncomfortable: [item.id: now.addingTimeInterval(-15 * 86_400)], now: now)
        #expect(policy.violations(protocol: item, pace: pace, minutes: 5, personal: old).isEmpty)
    }

    @Test func durationsOutsideTheReleasedRangeAreBlocked() {
        let sigh = library[protocolID: "soft-sigh"]!
        #expect(policy.violations(protocol: sigh, pace: sigh.pace(nil), minutes: 10) == [.durationNotReleased])
        #expect(policy.violations(protocol: sigh, pace: sigh.pace(nil), minutes: 45) == [.durationNotReleased, .sessionTooLong])
    }
}
