import CoreHaptics
import Foundation
import LentoCore
import SwiftUI
import Testing
import UserNotifications
@testable import Lento

@Suite("Colour, sound and haptics") struct DesignTests {
    /// WCAG AA for body text, in both appearances.
    @Test(arguments: [
        (Token.text, Token.background), (.text, .surface), (.textSecondary, .background), (.textSecondary, .surface), (.accent, .background), (.accent, .surface),
        (.onAction, .action), (.onStage, .stage), (.onStageSecondary, .stage), (.caution, .background), (.caution, .surface),
    ])
    func textIsReadable(pair: (Token, Token)) {
        #expect(pair.0.light.contrast(to: pair.1.light) >= 4.5, "light")
        #expect(pair.0.dark.contrast(to: pair.1.dark) >= 4.5, "dark")
    }

    /// SwiftUI does both on background threads. Being tied to the main actor would crash there.
    @Test func coloursAndExportsWorkOnAnyThread() async {
        let colours = Token.allCases.map { UIColor(Color.token($0)) }
        await Task.detached {
            for colour in colours { _ = colour.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)) }
            #expect(ExportFile(data: Data([1])).data.count == 1)
        }.value
    }

    @Test func tappingAReminderOpensItsSession() {
        let delegate = ReminderDelegate()
        var opened: [URL] = []
        delegate.open = { opened.append($0) }
        let link = SessionLink(protocolID: "long-exhale", minutes: 3, source: .routine).url
        delegate.handle(action: UNNotificationDefaultActionIdentifier, link: link, body: "")
        delegate.handle(action: UNNotificationDismissActionIdentifier, link: link, body: "")
        #expect(opened == [link])
        #expect(SessionLink(url: link)?.protocolID == "long-exhale")
    }

    @Test func textIsReadableOnTheStage() {
        for shade in StageBackground.shades {
            for text in [Token.onStage.light, Token.onStageSecondary.light, Brand.lime] { #expect(text.contrast(to: shade) >= 4.5) }
        }
    }

    @Test func brandColoursAreExact() {
        #expect([Brand.forest, Brand.sage, Brand.lime, Brand.ivory, Brand.slate].map(\.hex) == [0x192923, 0xB6D7BC, 0xDCEBCE, 0xF5F4EE, 0x738681])
        #expect(Brand.forest.contrast(to: Brand.lime) >= 4.5)
    }

    @Test(arguments: SoundSynth.Cue.allCases) func tonesAreSoft(cue: SoundSynth.Cue) {
        let samples = SoundSynth.tone(cue)
        #expect(samples.allSatisfy { abs($0) <= 0.25 })
        #expect(abs(samples[0]) < 0.001 && abs(samples[samples.count - 1]) < 0.001, "No click at either end")
        #expect(samples.contains { abs($0) > 0.03 })
    }

    @Test(arguments: [true, false]) func ambienceLoopsWithoutASeam(shore: Bool) {
        let samples = SoundSynth.ambience(shore: shore, seconds: 6)
        let steps = zip(samples, samples.dropFirst()).map { abs($1 - $0) }
        #expect(abs(samples[0] - samples[samples.count - 1]) <= (steps.max() ?? 0) * 1.5)
        #expect(samples.allSatisfy { abs($0) <= 0.14 })
    }

    @Test func hapticsNeverOutlastTheBreath() throws {
        for kind in PhaseKind.allCases {
            let pattern = try HapticGuide.pattern(for: BreathworkPhase(kind: kind, seconds: 5))
            #expect(pattern.duration <= 5.01)
        }
    }

    @Test func overlappingSleepCountsOnce() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        func hours(_ from: Double, _ to: Double) -> DateInterval { DateInterval(start: start + from * 3600, end: start + to * 3600) }
        #expect(HealthKitService.duration(of: [hours(0, 3), hours(1, 2), hours(2, 5), hours(6, 7)]) == 6 * 3600)
        #expect(HealthKitService.duration(of: []) == 0)
    }

    @Test func germanCountsAreCorrect() throws {
        let german = try #require(Bundle.main.path(forResource: "de", ofType: "lproj").flatMap(Bundle.init(path:)))
        let locale = Locale(identifier: "de")
        #expect(String(localized: "\(1) minutes", bundle: german, locale: locale) == "1 Minute")
        #expect(String(localized: "\(3) minutes", bundle: german, locale: locale) == "3 Minuten")
        #expect(String(localized: "\(1) sessions", bundle: german, locale: locale) == "1 Session")
    }

    @Test func bundledContentLoads() throws {
        let library = try TestApp().model.library
        #expect(library.protocols.count == 7 && library.articles.count == 9 && library.sources.count == 19)
    }
}
