import LentoCore
import SwiftUI

/// The longer check-in. Everything is optional and every tap already counts.
struct CheckInSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var entry: DailyCheckIn?

    private var current: DailyCheckIn { entry ?? model.currentCheckIn ?? DailyCheckIn(date: model.services.time.now) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    group("Stress") {
                        LevelPicker(title: "Stress", value: current.stress, label: Copy.stress, low: "Calm", high: "Very stressed") { level in change { $0.stress = $0.stress == level ? nil : level } }
                    }
                    group("Energy") {
                        LevelPicker(title: "Energy", value: current.energy, label: Copy.energy, low: "Drained", high: "Full of energy") { level in change { $0.energy = $0.energy == level ? nil : level } }
                    }
                    group("Mood") {
                        Flow { ForEach(Mood.allCases, id: \.self) { mood in Choice(title: Copy.mood(mood), isOn: current.mood == mood) { change { $0.mood = $0.mood == mood ? nil : mood } } } }
                    }
                    group("How much time do you have?") {
                        MinutesPicker(options: [1, 2, 3, 5, 10], selection: current.availableMinutes) { minutes in change { $0.availableMinutes = $0.availableMinutes == minutes ? nil : minutes } }
                    }
                    group("What's going on?") {
                        Flow { ForEach(CheckInContext.allCases) { context in Choice(title: Copy.context(context), isOn: current.context == context) { change { $0.context = $0.context == context ? nil : context } } } }
                    }
                }
                .padding(Spacing.gutter)
            }
            .background(.lentoBackground)
            .foregroundStyle(.lentoText)
            .navigationTitle("Check-in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("check-in-done") } }
        }
    }

    private func change(_ edit: (inout DailyCheckIn) -> Void) {
        var next = current
        edit(&next)
        entry = next
        model.checkIn(next)
    }

    private func group(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            content()
        }
    }
}
