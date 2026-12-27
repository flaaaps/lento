import Foundation
import Testing
@testable import LentoCore

@Suite("Recommendation engine")
struct RecommendationTests {
    let library = Shared.library
    var engine: RecommendationEngine { RecommendationEngine(library: library) }
    let noon = date("2026-12-29T13:00:00+01:00")

    private func context(_ now: Date? = nil, experience: ExperienceLevel = .some, configure: (inout RecommendationContext) -> Void = { _ in }) -> RecommendationContext {
        var profile = UserProfile()
        profile.experience = experience
        var context = RecommendationContext(now: now ?? noon, calendar: calendar(), profile: profile)
        configure(&context)
        return context
    }

    // MARK: Shared fixtures

    struct File: Decodable {
        struct Case: Decodable {
            struct CheckIn: Decodable { var stress, energy, availableMinutes, minutesAgo: Int?; var mood: Mood?; var context: CheckInContext? }
            struct Expect: Decodable { var `protocol`, firstReason: String?; var category: BreathCategory?; var maxMinutes: Int?; var gentle: Bool? }
            var name: String; var now: String; var checkIn: CheckIn?; var busy: [[String]]?; var gentleOnly: Bool?; var expect: Expect
        }
        var timeZone: String; var cases: [Case]
    }

    @Test func matchesSharedFixtures() throws {
        let data = try Shared.fixture("recommendations.json")
        let file = try JSONDecoder().decode(File.self, from: data)
        let raw = (try JSONSerialization.jsonObject(with: data) as! [String: Any])["cases"] as! [[String: Any]]
        for (item, json) in zip(file.cases, raw) {
            let now = date(item.now)
            let profile = try LentoCoding.decode(JSONSerialization.data(withJSONObject: json["profile"] ?? [String: Any]()), over: UserProfile())
            var context = RecommendationContext(now: now, calendar: calendar(file.timeZone), profile: profile, gentleOnly: item.gentleOnly ?? false)
            if let check = item.checkIn {
                context.checkIn = DailyCheckIn(date: now.addingTimeInterval(-Double(check.minutesAgo ?? 1) * 60), stress: check.stress, energy: check.energy, mood: check.mood, availableMinutes: check.availableMinutes, context: check.context)
            }
            if let busy = item.busy {
                context.availability = CalendarAvailability(range: DateInterval(start: calendar().startOfDay(for: now), duration: 86_400), events: busy.map { BusyInterval(start: date($0[0]), end: date($0[1])) })
            }
            let result = try #require(engine.recommend(context), "\(item.name)")
            let chosen = try #require(library[protocolID: result.option.protocolID])
            if let id = item.expect.protocol { #expect(chosen.id == id, "\(item.name): \(result.scores)") }
            if let category = item.expect.category { #expect(chosen.categories.contains(category), "\(item.name): \(chosen.id)") }
            if let limit = item.expect.maxMinutes { #expect(result.option.minutes <= limit, "\(item.name): \(result.option.minutes)") }
            if let gentle = item.expect.gentle { #expect(chosen.pace(result.option.paceID).gentle == gentle, "\(item.name)") }
            if let reason = item.expect.firstReason { #expect(result.reasons.first?.key == reason, "\(item.name): \(result.reasons)") }
        }
    }

    // MARK: Safety wins

    @Test func safetyCannotBeOutscored() {
        // Loved for weeks, uncomfortable yesterday.
        var history = (2..<30).map { session("long-exhale", at: noon.addingTimeInterval(-Double($0) * 86_400), feelings: [.calmer], again: .yes) }
        history.append(session("long-exhale", at: noon.addingTimeInterval(-86_400), feelings: [.uncomfortable]))
        let result = engine.recommend(context(date("2026-12-29T21:45:00+01:00")) { $0.history = history })!
        #expect(result.option.protocolID != "long-exhale")
        #expect(!result.alternatives.contains { $0.protocolID == "long-exhale" })
        #expect(result.scores["long-exhale"] == nil)
    }

    @Test func everyCombinationStaysWithinSafetyLimits() {
        let personal = { (gentle: Bool, now: Date) in PersonalLimits(gentleOnly: gentle, now: now) }
        for hour in stride(from: 0, to: 24, by: 3) {
            for stress in [nil, 1, 5] as [Int?] {
                for experience in ExperienceLevel.allCases {
                    for gentle in [true, false] {
                        for minutes in [nil, 1, 3, 10] as [Int?] {
                            let now = calendar().startOfDay(for: noon).addingTimeInterval(Double(hour) * 3600)
                            let context = context(now, experience: experience) {
                                $0.gentleOnly = gentle
                                $0.checkIn = DailyCheckIn(date: now, stress: stress, availableMinutes: minutes)
                            }
                            let result = engine.recommend(context)!
                            for option in [result.option] + result.alternatives {
                                let item = library[protocolID: option.protocolID]!
                                #expect(library.safety.violations(protocol: item, pace: item.pace(option.paceID), minutes: option.minutes, personal: personal(gentle, now)).isEmpty)
                                #expect(item.experience <= experience)
                                if let minutes { #expect(option.minutes <= minutes) }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Adapting

    @Test func isDeterministic() {
        let context = context { $0.checkIn = DailyCheckIn(date: noon, stress: 3) }
        #expect(engine.recommend(context) == engine.recommend(context))
    }

    @Test func practiceNeverRaisesIntensity() {
        // Fifty perfect sessions at the lighter pace must not lead to the slower one.
        let history = (1...50).map { session("even-breath", at: noon.addingTimeInterval(-Double($0) * 86_400 / 2), feelings: [.moreFocused], pace: .comfortable, again: .yes, paceID: "light") }
        let result = engine.recommend(context(experience: .regular) {
            $0.history = history
            $0.checkIn = DailyCheckIn(date: noon, context: .study)
        })!
        #expect(result.option.protocolID == "even-breath")
        #expect(result.option.paceID == "light")
    }

    @Test func tooSlowLeadsToALighterPace() {
        let result = engine.recommend(context {
            $0.history = [session("even-breath", at: noon.addingTimeInterval(-3 * 86_400), pace: .tooSlow)]
            $0.checkIn = DailyCheckIn(date: noon, context: .study)
        })!
        #expect(result.option.protocolID == "even-breath" && result.option.paceID == "light")
    }

    @Test func tooFastLeadsToASlowerPaceAndSaysSo() {
        // Someone new gets the lighter pace, which is also the quicker one. Their answer has to be able to change that.
        let study = { (history: [CompletedSession]) in
            self.engine.recommend(self.context(experience: .new) {
                $0.history = history
                $0.checkIn = DailyCheckIn(date: self.noon, context: .study)
            })!
        }
        let before = study([])
        #expect(before.option.protocolID == "even-breath" && before.option.paceID == "light")
        let after = study([session("even-breath", at: noon.addingTimeInterval(-86_400), pace: .tooFast, paceID: "light")])
        #expect(after.option.protocolID == "even-breath" && after.option.paceID == "steady")
        #expect(after.reasons.first == before.reasons.first)
        #expect(after.reasons.dropFirst().first == .slowerPace)
    }

    @Test func techniquesWithoutASlowerPaceStepBack() {
        let rated = { (pace: PaceComfort) in self.engine.recommend(self.context { $0.history = [session("small-pause", at: self.noon.addingTimeInterval(-86_400), pace: pace)] })! }
        #expect(rated(.tooFast).scores["small-pause"]! < rated(.comfortable).scores["small-pause"]!)
        #expect(rated(.tooFast).scores["belly-breath"] == rated(.comfortable).scores["belly-breath"])
    }

    @Test func negativeFeedbackAndDismissalsMoveOn() {
        let first = engine.recommend(context())!
        let id = first.option.protocolID
        let disliked = engine.recommend(context { $0.history = [session(id, at: noon.addingTimeInterval(-86_400), feelings: [.moreTense], again: .no)] })!
        #expect(disliked.option.protocolID != id)
        let excluded = engine.recommend(context { $0.excluding = [id] })!
        #expect(excluded.option.protocolID != id)
        let skipped = engine.recommend(context { $0.dismissals = (0..<6).map { RecommendationDismissal(protocolID: id, date: noon.addingTimeInterval(-Double($0) * 3600)) } })!
        #expect(skipped.scores[id]! < first.scores[id]!)
    }

    @Test func feedbackIsBounded() {
        let loved = context { $0.history = (0..<200).map { session("small-pause", at: noon.addingTimeInterval(-Double($0) * 3600), feelings: [.calmer], again: .yes) } }
        #expect(engine.feedbackScore(for: "small-pause", context: loved) == library.rules.adjustments.maximum)
    }

    @Test func learnsUsualLength() {
        let history = (1...6).map { session("even-breath", at: noon.addingTimeInterval(-Double($0) * 86_400), minutes: 10) }
        #expect(RecommendationEngine.usualMinutes(context { $0.history = history }) == 10)
        #expect(RecommendationEngine.usualMinutes(context { $0.history = Array(history.prefix(4)) }) == 3)
    }

    // MARK: Missing data

    @Test func missingHealthDataIsNotZeroSleep() {
        #expect(HealthContext().freshSleepMinutes(now: noon, maxAgeHours: 18) == nil)
        #expect(HealthContext(sleepMinutes: 0, measuredAt: noon).freshSleepMinutes(now: noon, maxAgeHours: 18) == nil)
        #expect(HealthContext(sleepMinutes: 300, measuredAt: noon.addingTimeInterval(-40 * 3600)).freshSleepMinutes(now: noon, maxAgeHours: 18) == nil)
        let without = engine.recommend(context { $0.health = HealthContext() })!
        #expect(!without.reasons.contains(.shorterNight) && !without.signals.contains(.health))
        let short = engine.recommend(context { $0.health = HealthContext(sleepMinutes: 300, measuredAt: noon.addingTimeInterval(-6 * 3600)) })!
        #expect(short.reasons.contains(.shorterNight))
    }

    @Test func noCalendarMeansNoWindow() {
        let result = engine.recommend(context())!
        #expect(result.window == nil && !result.signals.contains(.calendar))
    }

    @Test func onlyRealAppointmentsTakeUpTime() {
        let end = noon.addingTimeInterval(1800)
        #expect(CalendarTreatment(start: noon, end: end) == .counts)
        #expect(CalendarTreatment(start: noon, end: end, isAllDay: true) == .allDay)
        #expect(CalendarTreatment(start: noon, end: end, isMarkedFree: true) == .markedFree)
        #expect(CalendarTreatment(start: noon, end: end, isDeclined: true) == .declined)
        #expect(CalendarTreatment(start: noon, end: end, isDeclined: true, isCancelled: true) == .cancelled)
        #expect(CalendarTreatment(start: noon, end: noon) == .noDuration)
        #expect(CalendarTreatment(start: end, end: noon) == .noDuration)
    }

    @Test func allDayEventsAndRunningMeetingsDoNotBlock() {
        let day = DateInterval(start: calendar().startOfDay(for: noon), duration: 86_400)
        let allDay = CalendarAvailability(range: day, events: [BusyInterval(start: day.start, end: day.end, isAllDay: true)])
        #expect(allDay.busy.isEmpty)
        let running = CalendarAvailability(range: day, events: [BusyInterval(start: noon.addingTimeInterval(-600), end: noon.addingTimeInterval(600))])
        #expect(engine.recommend(context { $0.availability = running }) != nil)
    }
}
