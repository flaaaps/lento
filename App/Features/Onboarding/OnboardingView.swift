import LentoCore
import SwiftUI

/// A short conversation that ends with a breath. Every question can be skipped.
struct OnboardingView: View {
    enum Step: Int, CaseIterable { case welcome, goals, you, day, guidance, safety, routine, firstSession }

    @Environment(AppModel.self) private var model
    @State private var step: Step = .welcome
    @State private var session: SessionLaunch?
    @State private var touchedRoutine = false

    var body: some View {
        Group {
            if step == .welcome { WelcomeStep(begin: next, skip: finish) } else { question }
        }
        .animation(.easeInOut(duration: 0.4), value: step)
        .fullScreenCover(item: $session) { SessionFlow(configuration: $0.configuration, app: model, onFinish: finish) }
    }

    private var question: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: back) { Image(systemName: "chevron.backward").font(.body.weight(.medium)).frame(width: 44, height: 44).contentShape(.rect) }
                    .accessibilityLabel(Text("Back"))
                Spacer()
                StepRings(step: step.rawValue, count: Step.allCases.count - 1)
                Spacer()
                Button("Skip", action: skip).frame(minWidth: 44, minHeight: 44).accessibilityIdentifier("onboarding-skip")
                    .opacity(step == .firstSession ? 0 : 1)
                    .accessibilityHidden(step == .firstSession)
                    .disabled(step == .firstSession)
            }
            .foregroundStyle(.lentoAccent)
            .padding(.horizontal, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 28) { content }
                    .padding(Spacing.gutter)
                    .lentoPage()
            }
            .id(step)
            .transition(.opacity)
            .scrollBounceBehavior(.basedOnSize)
        }
        .bottomAction {
            VStack(spacing: 4) {
                Button(primaryTitle, action: primary).buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("onboarding-next")
                if step == .firstSession { Button("Maybe later", action: finish).buttonStyle(QuietButtonStyle()).accessibilityIdentifier("onboarding-later") }
            }
        }
        .background(Color.lentoBackground.ignoresSafeArea())
        .foregroundStyle(.lentoText)
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .welcome: EmptyView()
        case .goals: GoalsStep()
        case .you: YouStep()
        case .day: DayStep()
        case .guidance: GuidanceStep()
        case .safety: SafetyStep()
        case .routine: RoutineStep()
        case .firstSession: FirstSessionStep()
        }
    }

    private var primaryTitle: LocalizedStringKey {
        switch step {
        case .safety: "Got it"
        case .firstSession: "Begin"
        default: "Continue"
        }
    }

    private func primary() {
        if step == .firstSession { startFirstSession() } else { next() }
    }

    private func next() {
        if step == .safety { model.update { $0.preferences.acknowledgedSafetyVersion = model.library.safety.policyVersion } }
        go(to: Step(rawValue: step.rawValue + 1) ?? .firstSession)
    }

    private func skip() {
        if step == .firstSession { finish() } else { go(to: Step(rawValue: step.rawValue + 1) ?? .firstSession) }
    }

    private func go(to next: Step) {
        if next == .routine, model.document.routine.slots.isEmpty { model.update { $0.routine = RoutineSuggester.suggest(for: $0.profile) } }
        step = next
    }

    private func back() { step = Step(rawValue: step.rawValue - 1) ?? .welcome }

    private func startFirstSession() {
        // The note was skipped. Beginning anyway means showing it again first.
        guard model.hasAcknowledgedSafety else { step = .safety; return }
        let item = model.library[protocolID: "small-pause"] ?? model.library.protocols[0]
        session = SessionLaunch(configuration: SessionConfiguration(protocolID: item.id, paceID: item.gentlestPace?.id ?? item.defaultPace, minutes: item.durations.customMin, source: .onboarding))
    }

    private func finish() { model.update { $0.onboardedAt = model.services.time.now } }
}

private struct WelcomeStep: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var begin: () -> Void
    var skip: () -> Void

    var body: some View {
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    RestingMark().frame(maxWidth: typeSize.isAccessibilitySize ? 140 : 260)
                    Wordmark().padding(.top, typeSize.isAccessibilitySize ? 24 : 48)
                    Text(verbatim: "Find your rhythm.").font(.title3).foregroundStyle(.lentoOnStageSecondary).padding(.top, 10)
                    Spacer(minLength: 32)
                    Text("Short breathing sessions that fit the day you're actually having.").fixedSize(horizontal: false, vertical: true).padding(.bottom, 28)
                    Button("Get started", action: begin).buttonStyle(PrimaryButtonStyle(ground: .stage)).accessibilityIdentifier("onboarding-begin")
                    Button("Skip and look around", action: skip).buttonStyle(QuietButtonStyle(ground: .stage)).padding(.top, 6).accessibilityIdentifier("onboarding-skip-all")
                }
                .multilineTextAlignment(.center)
                .padding(Spacing.gutter)
                .frame(maxWidth: 520, minHeight: screen.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(.lentoOnStage)
        .background(StageBackground().ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }
}

private struct StepRings: View {
    var step: Int
    var count: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...count, id: \.self) { index in
                Circle().strokeBorder(.lentoAccent, lineWidth: 1.3).background(Circle().fill(index <= step ? Color.lentoAccent : .clear)).frame(width: 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Step \(step) of \(count)"))
    }
}

private struct StepTitle: View {
    var title: LocalizedStringKey
    var detail: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.lentoVoice).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if let detail { Text(detail).foregroundStyle(.lentoSecondary).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

private struct GoalsStep: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        StepTitle(title: "What would you like?", detail: "Choose as many as you want.")
        Flow {
            ForEach(UserGoal.allCases) { goal in
                Choice(title: Copy.goal(goal), isOn: model.profile.goals.contains(goal)) {
                    model.update { if $0.profile.goals.contains(goal) { $0.profile.goals.remove(goal) } else { $0.profile.goals.insert(goal) } }
                }
                .accessibilityIdentifier("goal-\(goal.rawValue)")
            }
        }
    }
}

private struct YouStep: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        StepTitle(title: "How are your days?", detail: "Rough answers are enough. This isn't a test.")
        QuestionBlock("How often do you feel stressed?") {
            ForEach(StressFrequency.allCases, id: \.self) { option in
                Choice(title: Copy.stressFrequency(option), isOn: model.profile.stressFrequency == option) { model.update { $0.profile.stressFrequency = $0.profile.stressFrequency == option ? nil : option } }
            }
        }
        QuestionBlock("When does that usually happen?") {
            ForEach(DayPart.allCases, id: \.self) { part in
                Choice(title: Copy.dayPart(part), isOn: model.profile.stressfulParts.contains(part)) {
                    model.update { if $0.profile.stressfulParts.contains(part) { $0.profile.stressfulParts.remove(part) } else { $0.profile.stressfulParts.insert(part) } }
                }
            }
        }
        QuestionBlock("Have you done breathing exercises before?") {
            ForEach(ExperienceLevel.allCases, id: \.self) { level in
                Choice(title: Copy.experience(level), isOn: model.profile.experience == level) { model.update { $0.profile.experience = level } }
            }
        }
    }
}

private struct DayStep: View {
    var body: some View {
        StepTitle(title: "What does a usual day look like?", detail: "This helps with timing. You can change it whenever you like.")
        VStack(alignment: .leading, spacing: 18) { ScheduleFields() }.tint(.lentoAccent)
    }
}

private struct GuidanceStep: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        StepTitle(title: "How do you want to be guided?", detail: "You always see the breath on screen. Sound stays off unless you want it.")
        QuestionBlock("Also with") {
            Choice(title: String(localized: "Haptics"), isOn: model.preferences.guidance.haptics) { model.update { $0.preferences.guidance.haptics.toggle() } }
            Choice(title: String(localized: "Soft tones"), isOn: model.preferences.guidance.tones) { model.update { $0.preferences.guidance.tones.toggle() } }
            Choice(title: String(localized: "A voice"), isOn: model.preferences.guidance.voice) { model.update { $0.preferences.guidance.voice.toggle() } }
        }
        QuestionBlock("How long should a session be?") {
            ForEach([1, 2, 3, 5, 10], id: \.self) { value in
                Choice(title: Copy.minutes(value), isOn: model.profile.preferredMinutes == value) { model.update { $0.profile.preferredMinutes = value; $0.profile.dailyMinutes = max($0.profile.dailyMinutes, value) } }
            }
        }
        QuestionBlock("And at most per day?") {
            ForEach([5, 10, 15, 20], id: \.self) { value in
                Choice(title: Copy.minutes(value), isOn: model.profile.dailyMinutes == value) { model.update { $0.profile.dailyMinutes = value; $0.profile.preferredMinutes = min($0.profile.preferredMinutes, value) } }
            }
        }
    }
}

private struct SafetyStep: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        StepTitle(title: "Before you begin")
        SafetyText(policy: model.library.safety)
        GentleToggle().padding(.top, 4)
    }
}

/// The first thing given back: a small plan made from the answers, before any permission is asked for.
private struct RoutineStep: View {
    @Environment(AppModel.self) private var model
    @State private var editing: RoutineSlot?
    @State private var remindersRefused = false

    var body: some View {
        StepTitle(title: "This could be your rhythm.", detail: "A suggestion based on your answers. Change it, or do without.")
        VStack(spacing: 0) {
            ForEach(model.document.routine.slots) { slot in
                HStack {
                    Button { editing = slot } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(Copy.moment(slot.moment)), \(Copy.time(slot.time, calendar: model.calendar))").font(.title3)
                            Text("\(Copy.days(slot.days, calendar: model.calendar)), \(Copy.minutes(slot.minutes))").foregroundStyle(.lentoSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Edit"))
                    Button { model.update { document in document.routine.slots.removeAll { $0.id == slot.id } } } label: { Image(systemName: "xmark").font(.footnote.weight(.semibold)).frame(width: 44, height: 44).contentShape(.rect) }
                        .foregroundStyle(.lentoSecondary)
                        .accessibilityLabel(Text("Remove"))
                }
                .padding(.vertical, 12)
                Hairline()
            }
        }
        .sheet(item: $editing) { SlotEditor(slot: $0) }

        VStack(alignment: .leading, spacing: 24) {
            Text("Optional extras").font(.headline)
            VStack(alignment: .leading, spacing: 6) {
                Text("Reminders").fontWeight(.medium)
                if model.preferences.notifications.isEnabled {
                    Label("On, at most \(model.preferences.notifications.maxPerDay) a day", systemImage: "checkmark").foregroundStyle(.lentoSecondary)
                } else {
                    Text(remindersRefused ? "That's fine. Your plan works without reminders." : "A quiet nudge when it's time. No sound, and nothing personal on your lock screen.").foregroundStyle(.lentoSecondary)
                    if !remindersRefused {
                        Button("Turn on reminders") { Task { remindersRefused = await !model.enableReminders() } }.buttonStyle(QuietButtonStyle()).padding(.leading, -12)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Calendar").fontWeight(.medium)
                CalendarConnection()
            }
            Text("Apple Health can be connected later in Settings.").font(.subheadline).foregroundStyle(.lentoSecondary)
        }
    }
}

private struct FirstSessionStep: View {
    var body: some View {
        RestingMark()
            .frame(maxWidth: 180)
            .padding(28)
            .background { StageBackground().clipShape(.circle) }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        StepTitle(title: "Take a minute.", detail: "One light, easy minute to see how it feels. You can stop at any point.")
    }
}

private struct QuestionBlock<Options: View>: View {
    var title: LocalizedStringKey
    var options: Options

    init(_ title: LocalizedStringKey, @ViewBuilder options: () -> Options) {
        self.title = title
        self.options = options()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Flow { options }
        }
    }
}
