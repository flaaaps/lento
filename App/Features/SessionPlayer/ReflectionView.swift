import LentoCore
import SwiftUI

/// A short look back. Every answer is welcome, and so is none.
struct ReflectionView: View {
    let model: SessionModel
    var close: () -> Void

    @State private var feelings: Set<Feeling> = []
    @State private var pace: PaceComfort?
    @State private var again: AgainPreference?

    private var feedback: SessionFeedback { SessionFeedback(feelings: feelings, pace: pace, again: again, recordedAt: model.result?.endedAt ?? .now) }
    private var isPaced: Bool { model.engine.timeline.isPaced }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                VStack(alignment: .leading, spacing: 8) {
                    LentoMark(rings: 3).frame(width: 44, height: 44).padding(.bottom, 12)
                    Text("How do you feel now?").font(.lentoVoice).accessibilityAddTraits(.isHeader)
                    Text(summary).foregroundStyle(.lentoOnStageSecondary)
                }
                Flow {
                    ForEach(Feeling.allCases) { feeling in
                        Choice(title: Copy.feeling(feeling), isOn: feelings.contains(feeling), look: .stage) { toggle(feeling) }
                            .accessibilityIdentifier("feeling-\(feeling.rawValue)")
                    }
                }
                if feelings.contains(.uncomfortable) || feelings.contains(.moreTense) {
                    Text(feelings.contains(.uncomfortable) ? "Thanks for telling us. We won't suggest this one for a while." : "That happens, and it's good to know. We'll lean towards something else.")
                        .foregroundStyle(.lentoOnStageSecondary)
                        .transition(.opacity)
                }
                if isPaced {
                    question("Was the breathing pace comfortable?") {
                        ForEach(PaceComfort.allCases, id: \.self) { option in
                            Choice(title: Copy.paceComfort(option), isOn: pace == option, look: .stage) { pace = pace == option ? nil : option }
                                .accessibilityIdentifier("pace-\(option.rawValue)")
                        }
                    }
                    if let adaptation = model.adaptation(after: feedback) {
                        Text(Copy.paceAdaptation(adaptation)).foregroundStyle(.lentoOnStageSecondary).padding(.top, -16).transition(.opacity).accessibilityIdentifier("pace-note")
                    }
                }
                question("Would you do this session again?") {
                    ForEach(AgainPreference.allCases, id: \.self) { option in
                        Choice(title: Copy.again(option), isOn: again == option, look: .stage) { again = again == option ? nil : option }
                    }
                }
            }
            .padding(Spacing.gutter)
            .padding(.top, 24)
            .lentoPage()
            .animation(.easeInOut(duration: 0.25), value: feedback)
        }
        .scrollBounceBehavior(.basedOnSize)
        .bottomAction(ground: StageBackground.bottom) { Button("Done", action: finish).buttonStyle(PrimaryButtonStyle(ground: .stage)).accessibilityIdentifier("reflection-done") }
        .foregroundStyle(.lentoOnStage)
    }

    private func question(_ title: LocalizedStringKey, @ViewBuilder options: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Flow { options() }
        }
    }

    private var summary: String {
        let seconds = model.result?.completedSeconds ?? 0
        let name = model.item.name.localized
        if seconds < 60 { return String(localized: "\(name), less than a minute") }
        return String(localized: "\(name), \(Int((Double(seconds) / 60).rounded())) min")
    }

    /// "About the same" and a change contradict each other, everything else can be combined.
    private func toggle(_ feeling: Feeling) {
        if feelings.contains(feeling) { feelings.remove(feeling); return }
        if feeling == .aboutTheSame { feelings.subtract([.calmer, .moreFocused, .moreTense]) } else if feeling != .uncomfortable { feelings.remove(.aboutTheSame) }
        if feeling == .calmer { feelings.remove(.moreTense) }
        if feeling == .moreTense { feelings.remove(.calmer) }
        feelings.insert(feeling)
    }

    private func finish() {
        var answers = feedback
        answers.recordedAt = .now
        model.give(answers)
        close()
    }
}
