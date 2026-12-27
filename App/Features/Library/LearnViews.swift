import LentoCore
import SwiftUI

struct ArticleList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.library.articles) { article in
                NavigationLink(value: article) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(article.title.localized).font(.lentoTitle)
                        Text(article.lead.localized).foregroundStyle(.lentoSecondary).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 18)
                    .contentShape(.rect)
                    .foregroundStyle(.lentoText)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("article-\(article.id)")
                Hairline()
            }
            NavigationLink { SourceList() } label: {
                Text("All sources").foregroundStyle(.lentoAccent).padding(.vertical, 18).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}

struct ArticleView: View {
    @Environment(AppModel.self) private var model
    var article: LearnArticle

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(article.title.localized).font(.system(.largeTitle, design: .rounded, weight: .regular)).accessibilityAddTraits(.isHeader)
                Text(article.lead.localized).font(.lentoVoiceSmall).foregroundStyle(.lentoSecondary)
                ForEach(article.body, id: \.self) { Text($0.localized).lineSpacing(4).fixedSize(horizontal: false, vertical: true) }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Sources").font(.headline).padding(.top, 16)
                    ForEach(article.sources, id: \.self) { id in
                        if let source = model.library[sourceID: id] { NavigationLink(value: source) { SourceRow(source: source) }.buttonStyle(.plain) }
                    }
                }
                Text(Copy.review(article.reviewStatus)).font(.footnote).foregroundStyle(.lentoSecondary)
            }
            .padding(Spacing.gutter)
            .lentoPage()
        }
        .background(.lentoBackground)
        .foregroundStyle(.lentoText)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SourceList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text("Includes studies that found no benefit.").foregroundStyle(.lentoSecondary).padding(.bottom, 12)
                ForEach(model.library.sources.sorted { ($1.year, $0.id) < ($0.year, $1.id) }) { source in
                    NavigationLink(value: source) { SourceRow(source: source, note: source.title) }.buttonStyle(.plain)
                    Hairline()
                }
            }
            .padding(Spacing.gutter)
            .lentoPage()
        }
        .background(.lentoBackground)
        .navigationTitle("Sources")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: EvidenceSource.self) { SourceView(source: $0) }
    }
}

struct SourceView: View {
    var source: EvidenceSource

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(source.title).font(.lentoVoiceSmall).accessibilityAddTraits(.isHeader)
                    Text(source.authors).foregroundStyle(.lentoSecondary)
                    Text(verbatim: "\(source.journal), \(source.year)").foregroundStyle(.lentoSecondary)
                }
                entry("Type", Copy.studyType(source.studyType))
                entry("Who was studied", source.participants.map { String(localized: "\(source.population.localized). \($0) participants.") } ?? source.population.localized)
                entry("What it found", source.findings.localized)
                entry("Limitations", source.limitations.localized)
                Link(destination: source.url) { Label("Open the source", systemImage: "arrow.up.forward").frame(maxWidth: .infinity) }
                    .buttonStyle(PrimaryButtonStyle())
                Text("Last checked on \(date). \(Copy.review(source.reviewStatus))").font(.footnote).foregroundStyle(.lentoSecondary)
            }
            .padding(Spacing.gutter)
            .lentoPage()
        }
        .background(.lentoBackground)
        .foregroundStyle(.lentoText)
        .navigationTitle(source.shortCitation)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var date: String {
        (try? Date(source.lastReviewed, strategy: .iso8601.year().month().day()))?.formatted(date: .long, time: .omitted) ?? source.lastReviewed
    }

    private func entry(_ title: LocalizedStringKey, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct SafetyPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView { SafetyText(policy: model.library.safety, isComplete: true).padding(Spacing.gutter).lentoPage() }
            .background(.lentoBackground)
            .navigationTitle("Safety")
            .navigationBarTitleDisplayMode(.inline)
    }
}
