import Foundation
import Testing
@testable import LentoCore

@Suite("Choosing a rhythm")
struct PaceTests {
    let library = Shared.library
    var selector: PaceSelector { PaceSelector(protocols: library.protocols, safety: library.safety) }
    let noon = date("2026-12-29T13:00:00+01:00")

    struct File: Decodable {
        struct Case: Decodable {
            struct Entry: Decodable { var `protocol`, pace: String; var comfort: PaceComfort?; var completed: Bool?; var feelings: Set<Feeling>? }
            struct Expect: Decodable { var pace: String; var adaptation: String? }
            var name, `protocol`: String; var experience: ExperienceLevel; var gentleOnly, highStress: Bool?; var history: [Entry]?; var expect: Expect
        }
        var cases: [Case]
    }

    @Test func matchesSharedFixtures() throws {
        for item in try JSONDecoder().decode(File.self, from: Shared.fixture("paces.json")).cases {
            let entries = item.history ?? []
            let history = entries.enumerated().map { index, entry in
                session(entry.protocol, at: noon.addingTimeInterval(Double(index - entries.count) * 86_400), outcome: entry.completed == false ? .endedEarly : .completed,
                        feelings: entry.feelings ?? [], pace: entry.comfort, paceID: entry.pace)
            }
            let technique = try #require(library[protocolID: item.protocol])
            // The order in which sessions are stored must not matter.
            for history in [history, history.reversed()] {
                let choice = selector.choose(for: technique, history: history, experience: item.experience, gentleOnly: item.gentleOnly ?? false, isHighStress: item.highStress ?? false)
                #expect(choice.pace.id == item.expect.pace, "\(item.name)")
                #expect(choice.adaptation.map { "\($0)" } == item.expect.adaptation, "\(item.name)")
            }
        }
    }

    /// Whatever someone answered before, nothing outside the released and allowed rhythms is ever chosen,
    /// and the reason that is given is true.
    @Test func everyAnswerStaysWithinSafetyLimits() {
        for rated in library.protocols {
            for ratedPace in rated.paces {
                for comfort in PaceComfort.allCases {
                    let history = [session(rated.id, at: noon.addingTimeInterval(-86_400), pace: comfort, paceID: ratedPace.id)]
                    for item in library.protocols {
                        for gentle in [false, true] {
                            let allowed = library.safety.availablePaces(for: item, gentleOnly: gentle)
                            guard !allowed.isEmpty else { continue }
                            for stressed in [false, true] {
                                for experience in ExperienceLevel.allCases {
                                    let choice = selector.choose(for: item, history: history, experience: experience, gentleOnly: gentle, isHighStress: stressed)
                                    #expect(allowed.contains(choice.pace))
                                    if stressed, allowed.contains(where: \.gentle) { #expect(choice.pace.gentle) }
                                    guard let rate = choice.pace.breathsPerMinute, let before = ratedPace.breathsPerMinute else { #expect(choice.adaptation == nil); continue }
                                    switch choice.adaptation {
                                    case .slower: #expect(comfort == .tooFast && rate < before)
                                    case .lighter: #expect(comfort == .tooSlow && rate > before)
                                    case .nothingSlower: #expect(comfort == .tooFast && rate >= before)
                                    case nil: break
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
