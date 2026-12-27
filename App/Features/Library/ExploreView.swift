import LentoCore
import SwiftUI

struct ExploreView: View {
    private enum Section: Hashable { case practice, learn }

    @Environment(AppModel.self) private var model
    @State private var section: Section = .practice
    @State private var need: BreathCategory?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Picker("Section", selection: $section) {
                        Text("Practise").tag(Section.practice)
                        Text("Learn").tag(Section.learn)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Spacing.gutter)
                    switch section {
                    case .practice: practice
                    case .learn: ArticleList().padding(.horizontal, Spacing.gutter)
                    }
                }
                .padding(.vertical, 12)
                .lentoPage()
            }
            .background(.lentoBackground)
            .navigationTitle("Explore")
            .navigationDestination(for: BreathworkProtocol.self) { ProtocolDetailView(item: $0) }
            .navigationDestination(for: LearnArticle.self) { ArticleView(article: $0) }
            .navigationDestination(for: EvidenceSource.self) { SourceView(source: $0) }
        }
    }

    private var practice: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    Choice(title: String(localized: "All"), isOn: need == nil) { need = nil }
                    ForEach(BreathCategory.allCases) { category in
                        Choice(title: Copy.category(category), isOn: need == category) { need = need == category ? nil : category }
                    }
                }
                .padding(.horizontal, Spacing.gutter)
            }
            .scrollIndicators(.hidden)
            LazyVStack(spacing: 0) {
                ForEach(items) { item in
                    NavigationLink(value: item) { ProtocolRow(item: item) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("protocol-\(item.id)")
                    if item.id != items.last?.id { Hairline() }
                }
            }
            .padding(.horizontal, Spacing.gutter)
            .animation(.easeInOut(duration: 0.25), value: need)
        }
    }

    private var items: [BreathworkProtocol] {
        guard let need else { return model.library.protocols }
        return model.library.protocols.filter { $0.categories.contains(need) }.sorted { $0.suitability(for: need) > $1.suitability(for: need) }
    }
}

private struct ProtocolRow: View {
    @Environment(AppModel.self) private var model
    var item: BreathworkProtocol

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            BreathGlyph(pace: item.pace(nil)).padding(.top, 4)
            VStack(alignment: .leading, spacing: 5) {
                Text(item.name.localized).font(.lentoTitle)
                Text(item.summary.localized).foregroundStyle(.lentoSecondary).multilineTextAlignment(.leading)
                if model.preferences.gentleOnly, model.library.safety.availablePaces(for: item, gentleOnly: true).isEmpty {
                    Text("Not available while “Keep it gentle” is on").font(.footnote).foregroundStyle(.lentoCaution)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 18)
        .contentShape(.rect)
        .foregroundStyle(.lentoText)
    }
}
