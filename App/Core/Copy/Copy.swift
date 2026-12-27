import Foundation
import LentoCore

/// Turns typed values from the core into words. Calm, direct, no judgement.
enum Copy {
    /// The language the interface is shown in, so reviewed content always matches it.
    static let language: ContentLanguage = Bundle.main.preferredLocalizations.first?.hasPrefix("de") == true ? .de : .en

    static func greeting(at time: TimeOfDay, name: String) -> String {
        let name = name.trimmingCharacters(in: .whitespaces)
        switch (DayPart(time), name.isEmpty) {
        case (.morning, true): return String(localized: "Good morning")
        case (.morning, false): return String(localized: "Good morning, \(name)")
        case (.midday, true), (.afternoon, true): return String(localized: "Hello")
        case (.midday, false), (.afternoon, false): return String(localized: "Hello, \(name)")
        case (.evening, true): return String(localized: "Good evening")
        case (.evening, false): return String(localized: "Good evening, \(name)")
        case (.night, true): return String(localized: "Still up?")
        case (.night, false): return String(localized: "Still up, \(name)?")
        }
    }

    // MARK: Recommendations

    /// The sentence on the Today screen.
    static func headline(_ reason: RecommendationReason) -> String {
        switch reason {
        case .beforeCommitment(let minutes): String(localized: "Your next appointment starts in \(minutes) minutes. There's room for a breath.")
        case .highStress: String(localized: "That sounds like a lot. Let's keep this simple.")
        case .context(.work): String(localized: "A short step away from work.")
        case .context(.study): String(localized: "A steady rhythm before you go on.")
        case .context(.beforeMeeting): String(localized: "Take a moment before you go in.")
        case .context(.afterWork): String(localized: "Work is done. Take a moment to switch off.")
        case .context(.beforeSleep): String(localized: "Make some room between your day and your night.")
        case .context(.overwhelmed): String(localized: "One thing at a time. This one is easy.")
        case .context(.takingABreak): String(localized: "A real break, even a short one.")
        case .context(.justBecause): String(localized: "No reason needed.")
        case .shortOnTime(let minutes): minutes <= 1 ? String(localized: "One minute is enough for a pause.") : String(localized: "You've got \(minutes) minutes. Make them yours.")
        case .mood(.scattered): String(localized: "Let's bring things into one rhythm.")
        case .mood(.restless), .mood(.tense): String(localized: "Let's slow things down.")
        case .mood: String(localized: "Something gentle, if you like.")
        case .afterWork: String(localized: "Your workday is behind you. Take a moment to switch off.")
        case .evening: String(localized: "Make some room between your day and your night.")
        case .morning: String(localized: "Start the day at your own pace.")
        case .busyDay: String(localized: "Your day is full. A short pause can still be yours.")
        case .lowEnergy: String(localized: "Something light, with nothing to achieve.")
        case .shorterNight: String(localized: "After a shorter night, keep it light.")
        case .goal(.lessStress): String(localized: "A little space in your day.")
        case .goal(.switchOff): String(localized: "A moment to leave things where they are.")
        case .goal(.eveningRoutine): String(localized: "A calm habit starts small.")
        case .goal(.consciousBreaks): String(localized: "Make room for a breath.")
        case .goal(.focus): String(localized: "A steady rhythm for a clear head.")
        case .goal(.regularPractice): String(localized: "Pick up your rhythm.")
        case .goal(.wellbeing): String(localized: "A few minutes, just for you.")
        case .likedBefore: String(localized: "You've liked this one before.")
        case .somethingDifferent: String(localized: "Something a little different today.")
        case .simpleStart: String(localized: "An easy place to start.")
        case .slowerPace: String(localized: "A little slower this time.")
        case .lighterPace: String(localized: "A little lighter this time.")
        case .neutral: String(localized: "Take a moment.")
        }
    }

    /// The same reason as a fact, for the explanation sheet.
    static func fact(_ reason: RecommendationReason) -> String {
        switch reason {
        case .beforeCommitment(let minutes): String(localized: "Your calendar shows something in \(minutes) minutes.")
        case .highStress: String(localized: "You told us you feel stressed, so we chose something gentle.")
        case .context(let context): String(localized: "You chose “\(Copy.context(context))”.")
        case .shortOnTime(let minutes): String(localized: "You have \(minutes) minutes.")
        case .mood(let mood): String(localized: "You described your mood as “\(Copy.mood(mood))”.")
        case .afterWork: String(localized: "Your usual work hours just ended.")
        case .evening: String(localized: "It's close to your usual bedtime.")
        case .morning: String(localized: "It's close to the time you usually get up.")
        case .busyDay: String(localized: "Your calendar has more than five hours booked today.")
        case .lowEnergy: String(localized: "You said your energy is low.")
        case .shorterNight: String(localized: "Apple Health shows less than six hours of sleep.")
        case .goal(let goal): String(localized: "It fits your goal “\(Copy.goal(goal))”.")
        case .likedBefore: String(localized: "You rated this technique well before.")
        case .somethingDifferent: String(localized: "It's different from your last session.")
        case .simpleStart: String(localized: "It's easy to follow without any practice.")
        case .slowerPace: String(localized: "An earlier rhythm was too fast for you. This one is slower.")
        case .lighterPace: String(localized: "An earlier rhythm was too slow for you. This one has shorter breaths.")
        case .neutral: String(localized: "We don't know much about today, so this is a gentle default.")
        }
    }

    static func signal(_ signal: ContextSignal) -> String {
        switch signal {
        case .timeOfDay: String(localized: "Time of day")
        case .checkIn: String(localized: "Your check-in")
        case .goals: String(localized: "Your goals")
        case .schedule: String(localized: "Your usual day")
        case .calendar: String(localized: "Free and busy times")
        case .history: String(localized: "Earlier sessions")
        case .health: String(localized: "Sleep from Apple Health")
        }
    }

    // MARK: Labels

    static func goal(_ goal: UserGoal) -> String {
        switch goal {
        case .lessStress: String(localized: "Less stress day to day")
        case .switchOff: String(localized: "Switch off more easily")
        case .eveningRoutine: String(localized: "An evening routine")
        case .consciousBreaks: String(localized: "Real breaks")
        case .focus: String(localized: "Support my focus")
        case .regularPractice: String(localized: "Breathe regularly")
        case .wellbeing: String(localized: "General wellbeing")
        }
    }

    static func category(_ category: BreathCategory) -> String {
        switch category {
        case .quickBreak: String(localized: "Quick break")
        case .relax: String(localized: "Relax")
        case .focus: String(localized: "Focus")
        case .unwind: String(localized: "Unwind")
        case .evening: String(localized: "Evening")
        case .dailyBalance: String(localized: "Daily balance")
        case .awareness: String(localized: "Breath awareness")
        }
    }

    static func context(_ context: CheckInContext) -> String {
        switch context {
        case .work: String(localized: "Work")
        case .study: String(localized: "Studying")
        case .beforeMeeting: String(localized: "Before a meeting")
        case .afterWork: String(localized: "After work")
        case .beforeSleep: String(localized: "Before sleep")
        case .overwhelmed: String(localized: "Overwhelmed")
        case .takingABreak: String(localized: "Taking a break")
        case .justBecause: String(localized: "Just because")
        }
    }

    static func mood(_ mood: Mood) -> String {
        switch mood {
        case .calm: String(localized: "Calm")
        case .content: String(localized: "Content")
        case .scattered: String(localized: "Scattered")
        case .restless: String(localized: "Restless")
        case .tense: String(localized: "Tense")
        case .low: String(localized: "Low")
        }
    }

    static func stress(_ level: Int) -> String {
        switch level {
        case 1: String(localized: "Calm", comment: "Stress level 1 of 5")
        case 2: String(localized: "Mostly calm")
        case 3: String(localized: "In between")
        case 4: String(localized: "Stressed")
        default: String(localized: "Very stressed")
        }
    }

    static func energy(_ level: Int) -> String {
        switch level {
        case 1: String(localized: "Drained")
        case 2: String(localized: "Low energy")
        case 3: String(localized: "Okay")
        case 4: String(localized: "Awake")
        default: String(localized: "Full of energy")
        }
    }

    static func feeling(_ feeling: Feeling) -> String {
        switch feeling {
        case .calmer: String(localized: "Calmer")
        case .moreFocused: String(localized: "More focused")
        case .aboutTheSame: String(localized: "About the same")
        case .moreTense: String(localized: "More tense")
        case .uncomfortable: String(localized: "Uncomfortable")
        }
    }

    static func paceAdaptation(_ adaptation: PaceSelector.Adaptation) -> String {
        switch adaptation {
        case .slower: String(localized: "Good to know. We'll lean towards a slower rhythm.")
        case .lighter: String(localized: "Good to know. We'll lean towards shorter breaths.")
        case .nothingSlower: String(localized: "There's no slower rhythm for this technique right now. We'll lean towards others.")
        }
    }
    static func paceComfort(_ pace: PaceComfort) -> String {
        switch pace {
        case .tooSlow: String(localized: "Too slow")
        case .comfortable: String(localized: "Comfortable")
        case .tooFast: String(localized: "Too fast")
        }
    }

    static func again(_ again: AgainPreference) -> String {
        switch again {
        case .yes: String(localized: "Yes")
        case .maybe: String(localized: "Maybe")
        case .no: String(localized: "No")
        }
    }

    static func dayPart(_ part: DayPart) -> String {
        switch part {
        case .morning: String(localized: "Morning")
        case .midday: String(localized: "Midday")
        case .afternoon: String(localized: "Afternoon")
        case .evening: String(localized: "Evening")
        case .night: String(localized: "Night")
        }
    }

    static func experience(_ level: ExperienceLevel) -> String {
        switch level {
        case .new: String(localized: "New to me")
        case .some: String(localized: "Tried it a few times")
        case .regular: String(localized: "I practise regularly")
        }
    }

    static func stressFrequency(_ frequency: StressFrequency) -> String {
        switch frequency {
        case .rarely: String(localized: "Rarely")
        case .sometimes: String(localized: "Sometimes")
        case .often: String(localized: "Often")
        case .mostDays: String(localized: "Most days")
        }
    }

    static func moment(_ moment: RoutineMoment) -> String {
        switch moment {
        case .morning: String(localized: "Morning session")
        case .pause: String(localized: "Pause")
        case .evening: String(localized: "Evening session")
        }
    }

    static func ambient(_ sound: AmbientSound) -> String {
        switch sound {
        case .none: String(localized: "Off")
        case .air: String(localized: "Air")
        case .shore: String(localized: "Shore")
        }
    }

    static func reminderKind(_ kind: ReminderKind) -> String {
        switch kind {
        case .routine: String(localized: "Pauses and mornings")
        case .windDown: String(localized: "Evenings")
        case .beforeMeeting: String(localized: "Before appointments")
        }
    }

    static func evidence(_ level: EvidenceLevel) -> String {
        switch level {
        case .wellStudied: String(localized: "Well studied")
        case .promising: String(localized: "Promising findings")
        case .limited: String(localized: "Limited evidence")
        }
    }

    static func studyType(_ type: StudyType) -> String {
        switch type {
        case .metaAnalysis: String(localized: "Meta-analysis")
        case .systematicReview: String(localized: "Systematic review")
        case .randomisedTrial: String(localized: "Randomised trial")
        case .experiment: String(localized: "Lab experiment")
        case .pilot: String(localized: "Pilot study")
        case .review: String(localized: "Overview article")
        case .guidance: String(localized: "Public guidance")
        }
    }

    static func review(_ status: ReviewStatus) -> String {
        switch status {
        case .draft: String(localized: "Draft")
        case .sourceChecked: String(localized: "Checked against the published sources. Not yet reviewed by an independent expert.")
        case .expertReviewed: String(localized: "Reviewed by a qualified expert.")
        }
    }

    // MARK: Session

    static func phase(_ kind: PhaseKind) -> String {
        switch kind {
        case .inhale: String(localized: "Breathe in")
        case .topUp: String(localized: "A little more")
        case .exhale: String(localized: "Breathe out")
        case .hold: String(localized: "Rest")
        case .open: String(localized: "Notice")
        }
    }

    static func spoken(_ phase: BreathworkPhase) -> String { phase.cue?.text(language) ?? Copy.phase(phase.kind) }

    static func rhythm(_ pace: BreathPace) -> String {
        guard pace.breathsPerMinute != nil else { return pace.name.text(language) }
        return pace.phases.map { $0.seconds.formatted(.number.precision(.fractionLength(0...1))) }.joined(separator: " – ")
    }

    // MARK: Reminders. Never mention stress or health, they appear on the lock screen.

    static func reminder(_ reminder: PlannedReminder) -> String {
        switch reminder.kind {
        case .beforeMeeting: return String(localized: "Take a moment before your next appointment.")
        case .windDown:
            let texts = [String(localized: "Ready to wind down?"), String(localized: "Make some room between your day and your night.")]
            return texts[abs(reminder.textVariant) % texts.count]
        case .routine:
            let texts = [String(localized: "A little room to breathe?"), String(localized: "\(reminder.minutes) minutes for yourself."), String(localized: "Take a moment.")]
            return texts[abs(reminder.textVariant) % texts.count]
        }
    }

    // MARK: Insights

    static func insight(_ insight: PersonalInsight, library: ContentLibrary) -> String {
        switch insight {
        case .favouriteTime(let part, _):
            switch part {
            case .morning: String(localized: "Most of your sessions happen in the morning.")
            case .midday: String(localized: "Most of your sessions happen around midday.")
            case .afternoon: String(localized: "Most of your sessions happen in the afternoon.")
            case .evening: String(localized: "You mostly take time to breathe in the evening.")
            case .night: String(localized: "Most of your sessions happen at night.")
            }
        case .usualLength(let minutes): String(localized: "Sessions of \(minutes) minutes fit your days most often.")
        case .comfortableTechnique(let id, let comfortable, let rated):
            String(localized: "You rate “\(library[protocolID: id]?.name.text(language) ?? id)” as comfortable more often than others: \(comfortable) of \(rated) times.")
        case .mostlyWeekdays: String(localized: "So far you've practised on weekdays only.")
        case .mostlyWeekends: String(localized: "Most of your sessions fall on weekends.")
        }
    }

    // MARK: Calendar

    /// `nil` for entries that count, because then there is nothing to explain.
    static func ignored(_ treatment: CalendarTreatment) -> String? {
        switch treatment {
        case .counts: nil
        case .allDay: String(localized: "Ignored, because it lasts all day")
        case .markedFree: String(localized: "Ignored, because it's marked as free")
        case .declined: String(localized: "Ignored, because you declined")
        case .cancelled: String(localized: "Ignored, because it was cancelled")
        case .noDuration: String(localized: "Ignored, because it has no length")
        }
    }

    // MARK: Formats

    static func hours(minutes: Int, width: Duration.UnitsFormatStyle.UnitWidth = .wide) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: width))
    }

    static func minutes(_ minutes: Int) -> String { String(localized: "\(minutes) min") }

    static func time(_ time: TimeOfDay, calendar: Calendar = .current) -> String {
        time.date(on: Date(timeIntervalSinceReferenceDate: 0), calendar: calendar).formatted(date: .omitted, time: .shortened)
    }

    static func clock(_ seconds: Double) -> String {
        Duration.seconds(max(0, seconds.rounded(.up))).formatted(.time(pattern: .minuteSecond))
    }

    static func weekday(_ day: Weekday, calendar: Calendar = .current) -> String { calendar.shortStandaloneWeekdaySymbols[day.calendarIndex - 1] }
    static func weekdayName(_ day: Weekday, calendar: Calendar = .current) -> String { calendar.standaloneWeekdaySymbols[day.calendarIndex - 1] }

    static func days(_ rule: DayRule, calendar: Calendar = .current) -> String {
        switch rule {
        case .everyDay: String(localized: "Every day")
        case .workdays: String(localized: "Workdays")
        case .freeDays: String(localized: "Days off")
        case .custom(let days): Weekday.ordered(calendar: calendar).filter(days.contains).map { weekday($0, calendar: calendar) }.formatted(.list(type: .and, width: .narrow))
        }
    }
}

extension LocalizedText {
    /// In the interface language.
    var localized: String { text(Copy.language) }
}
