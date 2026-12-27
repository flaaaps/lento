import LentoCore
import SwiftUI

struct ProtocolDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    var item: BreathworkProtocol
    @State private var minutes: Int?
    @State private var paceID: String?
    @State private var showsCustom = false

    private var paces: [BreathPace] { model.library.safety.availablePaces(for: item, gentleOnly: model.preferences.gentleOnly) }
    private var pace: BreathPace { paces.first { $0.id == (paceID ?? model.pace(for: item).pace.id) } ?? paces.first ?? item.pace(nil) }
    private var length: Int { minutes ?? item.durations.options.min { abs($0 - model.profile.preferredMinutes) < abs($1 - model.profile.preferredMinutes) } ?? item.durations.default }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.section) {
                rhythm
                VStack(alignment: .leading, spacing: 10) {
                    Text(item.intention.localized).font(.lentoVoiceSmall)
                    Text(item.summary.localized).foregroundStyle(.lentoSecondary)
                    if item.experience > model.profile.experience {
                        Text("Easier once you've done a few other sessions.").font(.subheadline).foregroundStyle(.lentoCaution)
                    }
                }
                options
                steps
                ScienceSection(item: item)
                keepInMind
            }
            .padding(.horizontal, Spacing.gutter)
            .padding(.bottom, 32)
            .lentoPage()
        }
        .background(.lentoBackground)
        .foregroundStyle(.lentoText)
        .navigationTitle(item.name.localized)
        .navigationBarTitleDisplayMode(.large)
        .bottomAction {
            Button(paces.isEmpty ? "Not available right now" : "Begin") {
                router.start(SessionConfiguration(protocolID: item.id, paceID: pace.id, minutes: length, source: .library), model: model)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(paces.isEmpty)
            .accessibilityIdentifier("begin-session")
        }
        .sheet(isPresented: $showsCustom) { CustomLengthSheet(range: item.durations.customMin...item.durations.customMax, minutes: length) { minutes = $0 } }
    }

    /// The breath itself is the illustration.
    private var rhythm: some View {
        VStack(alignment: .leading, spacing: 14) {
            BreathCurve(pace: pace, breaths: 3)
                .stroke(Brand.sage.color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .frame(height: 96)
                .padding(.top, 20)
            Text(description).font(.subheadline).foregroundStyle(.lentoOnStageSecondary)
        }
        .padding(20)
        .background(.lentoStage, in: .rect(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var description: String {
        guard pace.breathsPerMinute != nil else { return String(localized: "No rhythm to follow. You breathe the way you do.") }
        return pace.phases.map { "\(Copy.phase($0.kind)) \(Duration.seconds($0.seconds).formatted(.units(allowed: [.seconds], width: .abbreviated, fractionalPart: .show(length: $0.seconds == $0.seconds.rounded() ? 0 : 1))))" }.formatted(.list(type: .and, width: .narrow))
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Length").font(.headline)
                Flow {
                    ForEach(lengths, id: \.self) { value in
                        Choice(title: Copy.minutes(value), isOn: length == value) { minutes = value }.accessibilityIdentifier("minutes-\(value)")
                    }
                    Choice(title: String(localized: "Other"), isOn: false) { showsCustom = true }
                }
            }
            if paces.count > 1 {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Rhythm in seconds").font(.headline)
                    Flow {
                        ForEach(paces) { option in
                            Choice(title: "\(option.name.localized)  \(Copy.rhythm(option))", isOn: pace.id == option.id) { paceID = option.id }
                        }
                    }
                }
            }
        }
    }

    private var lengths: [Int] { item.durations.options.contains(length) ? item.durations.options : (item.durations.options + [length]).sorted() }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("How it goes")
            ForEach(item.howTo, id: \.self) { Text($0.localized).fixedSize(horizontal: false, vertical: true) }
        }
    }

    private var keepInMind: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Keep in mind")
            ForEach(item.restrictions, id: \.self) { restriction in
                if let text = model.library.safety.text(for: restriction) { Text(text.localized) }
            }
            NavigationLink("All safety notes") { SafetyPage() }.foregroundStyle(.lentoAccent)
        }
    }
}

private struct CustomLengthSheet: View {
    @Environment(\.dismiss) private var dismiss
    var range: ClosedRange<Int>
    @State var minutes: Int
    var choose: (Int) -> Void

    var body: some View {
        NavigationStack {
            Picker("Length", selection: $minutes) { ForEach(Array(range), id: \.self) { Text(Copy.minutes($0)).tag($0) } }
                .pickerStyle(.wheel)
                .navigationTitle("Length")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { choose(minutes); dismiss() } }
                }
        }
        .presentationDetents([.height(320)])
    }
}

/// What is known, how well, and what is not.
struct ScienceSection: View {
    @Environment(AppModel.self) private var model
    var item: BreathworkProtocol

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle("The science behind it")
            VStack(alignment: .leading, spacing: 14) {
                level("The technique in general", item.science.techniqueLevel)
                level("This rhythm and length", item.science.doseLevel)
            }
            paragraph("Why it's used", item.science.rationale)
            paragraph("What has been studied", item.science.studied)
            paragraph("How solid that is", item.science.confidence)
            paragraph("Where it falls short", item.science.limits)
            VStack(alignment: .leading, spacing: 0) {
                Text("Sources").font(.headline).padding(.bottom, 4)
                ForEach(item.science.references, id: \.source) { reference in
                    if let source = model.library[sourceID: reference.source] {
                        NavigationLink(value: source) { SourceRow(source: source, note: reference.relation.localized) }.buttonStyle(.plain)
                        if reference != item.science.references.last { Hairline() }
                    }
                }
            }
            Text(Copy.review(item.review.status)).font(.footnote).foregroundStyle(.lentoSecondary)
        }
    }

    private func level(_ title: LocalizedStringKey, _ level: EvidenceLevel) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline).foregroundStyle(.lentoSecondary)
            EvidenceLabel(level: level)
        }
        .accessibilityElement(children: .combine)
    }

    private func paragraph(_ title: LocalizedStringKey, _ text: LocalizedText) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text.localized).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct SourceRow: View {
    var source: EvidenceSource
    var note: String?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(source.shortCitation).fontWeight(.medium)
                Text(note ?? Copy.studyType(source.studyType)).font(.subheadline).foregroundStyle(.lentoSecondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.lentoSecondary).padding(.top, 4).accessibilityHidden(true)
        }
        .padding(.vertical, 12)
        .contentShape(.rect)
        .foregroundStyle(.lentoText)
    }
}
