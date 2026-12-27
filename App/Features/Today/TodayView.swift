import LentoCore
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @State private var showsSettings = false
    @State private var showsWhy = false
    @State private var showsCheckIn = false
    @State private var stageHeight: CGFloat = 0
    @State private var scroll: ScrollPlace = .top

    /// What lies behind the top bar decides how it looks.
    private enum ScrollPlace { case top, stage, page }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    stage.onGeometryChange(for: CGFloat.self, of: \.size.height) { stageHeight = $0 }
                    VStack(alignment: .leading, spacing: Spacing.section) {
                        if let notice = model.storageNotice { StorageNoticeView(notice: notice) }
                        checkIn
                        if !model.todaysPlan.isEmpty || model.nextGap != nil { today }
                        quickPause
                    }
                    .padding(.horizontal, Spacing.gutter)
                    .padding(.vertical, 32)
                    .lentoPage()
                }
            }
            .background(.lentoBackground)
            .onScrollGeometryChange(for: ScrollPlace.self) { geometry in
                let offset = geometry.contentOffset.y + geometry.contentInsets.top
                return offset < 12 ? .top : offset < stageHeight - 40 ? .stage : .page
            } action: { scroll = $1 }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(Copy.greeting(at: TimeOfDay(date: model.now, calendar: model.calendar), name: model.profile.name))
                        .foregroundStyle(.lentoOnStageSecondary)
                        .opacity(scroll == .top ? 1 : 0)
                        .animation(.easeOut(duration: 0.2), value: scroll)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.leading, 4)
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showsSettings = true } label: { Image(systemName: "person") }
                        .accessibilityLabel(Text("Settings"))
                        .accessibilityIdentifier("open-settings")
                }
            }
            .toolbarColorScheme(scroll == .page ? nil : .dark, for: .navigationBar)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showsSettings) { SettingsView() }
        .sheet(isPresented: $showsCheckIn) { CheckInSheet() }
        .sheet(isPresented: $showsWhy) { if let recommendation = model.recommendation { WhySheet(recommendation: recommendation) } }
    }

    // MARK: The recommendation

    private var stage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 120)
            if let recommendation = model.recommendation, let item = model.library[protocolID: recommendation.option.protocolID] {
                offer(recommendation, item)
            }
        }
        .padding(.horizontal, Spacing.gutter)
        .padding(.bottom, 28)
        .lentoPage()
        .frame(minHeight: 430)
        .background(alignment: .topTrailing) {
            RestingMark()
                .frame(width: 430, height: 430)
                // The rings fade before they reach the words.
                .mask { LinearGradient(stops: [.init(color: .black, location: 0.56), .init(color: .black.opacity(0.18), location: 0.66), .init(color: .clear, location: 0.85)], startPoint: .top, endPoint: .bottom) }
                .offset(x: 130, y: -104)
        }
        .background(alignment: .bottom) {
            // Taller than the content, so pulling down never reveals an edge.
            StageBackground().frame(height: 1600)
        }
        .clipShape(StageShape())
        .environment(\.colorScheme, .dark)
    }

    private func offer(_ recommendation: SessionRecommendation, _ item: BreathworkProtocol) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(Copy.headline(recommendation.reasons[0]))
                .font(.lentoVoice)
                .foregroundStyle(.lentoOnStage)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
                .accessibilityIdentifier("recommendation-headline")
            HStack(spacing: 6) {
                Text(item.name.localized).fontWeight(.medium)
                Text(verbatim: "·").accessibilityHidden(true)
                Text(Copy.minutes(recommendation.option.minutes))
            }
            .foregroundStyle(.lentoOnStageSecondary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("recommendation-session")
            Button("Begin") { start(recommendation.option, source: .recommendation) }
                .buttonStyle(PrimaryButtonStyle(ground: .stage))
                .accessibilityIdentifier("begin-recommendation")
            HStack {
                Button("Why this?") { showsWhy = true }.accessibilityIdentifier("why-this")
                Spacer()
                Button("Something else") { model.replaceRecommendation() }.accessibilityIdentifier("something-else")
            }
            .buttonStyle(QuietButtonStyle(ground: .stage))
            .padding(.horizontal, -12)
            .padding(.vertical, -6)
        }
        .animation(.easeInOut(duration: 0.35), value: recommendation.option)
    }

    // MARK: Check-in

    private var checkIn: some View {
        VStack(alignment: .leading, spacing: 18) {
            SectionTitle("How are you feeling right now?")
            LevelPicker(title: "Stress", value: model.currentCheckIn?.stress, label: Copy.stress, low: "Calm", high: "Very stressed") { level in
                var entry = model.currentCheckIn ?? DailyCheckIn(date: model.services.time.now)
                entry.stress = level
                withAnimation { model.checkIn(entry) }
            }
            Button(model.currentCheckIn == nil ? "Tell us more" : "Add or change details") { showsCheckIn = true }
                .buttonStyle(QuietButtonStyle())
                .padding(.leading, -12)
                .accessibilityIdentifier("check-in-details")
        }
    }

    // MARK: Routine

    private var today: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("Today")
            ForEach(model.todaysPlan) { entry in
                PlannedSessionRow(entry: entry) { start(entry) }
                if entry.id != model.todaysPlan.last?.id { Hairline() }
            }
            if let gap = model.nextGap {
                Label {
                    Text("There's a little space between \(gap.start.formatted(date: .omitted, time: .shortened)) and \(gap.end.formatted(date: .omitted, time: .shortened)).")
                } icon: { Image(systemName: "calendar").foregroundStyle(.lentoAccent) }
                    .font(.subheadline)
                    .foregroundStyle(.lentoSecondary)
                    .padding(.top, 8)
            }
        }
    }

    // MARK: Quick pause

    private var quickPause: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Just a quick pause")
            HStack(spacing: 10) {
                ForEach([1, 2, 3], id: \.self) { minutes in
                    Button { startQuickPause(minutes) } label: {
                        Text(Copy.minutes(minutes)).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                            .overlay { Capsule().strokeBorder(.lentoSecondary.opacity(0.45), lineWidth: 1) }
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.lentoText)
                    .accessibilityHint(Text("Starts right away"))
                    .accessibilityIdentifier("quick-\(minutes)")
                }
            }
        }
    }

    private func start(_ option: SessionRecommendation.Option, source: SessionSource) {
        router.start(SessionConfiguration(protocolID: option.protocolID, paceID: option.paceID, minutes: option.minutes, source: source), model: model)
    }

    private func start(_ entry: ScheduledSession) {
        router.open(SessionLink(protocolID: entry.protocolID, minutes: entry.minutes, source: .routine), model: model)
    }

    private func startQuickPause(_ minutes: Int) {
        router.open(SessionLink(protocolID: "small-pause", minutes: minutes, source: .quickPause), model: model)
    }
}

/// A gentle arc at the bottom, part of one very large ring.
nonisolated private struct StageShape: Shape {
    func path(in rect: CGRect) -> Path {
        let depth: CGFloat = 22
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY - 1000))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY - 1000))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - depth), control: CGPoint(x: rect.midX, y: rect.maxY + depth))
            path.closeSubpath()
        }
    }
}

struct PlannedSessionRow: View {
    @Environment(AppModel.self) private var model
    var entry: ScheduledSession
    var start: () -> Void

    var body: some View {
        Button(action: start) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(entry.date.formatted(date: .omitted, time: .shortened))
                    .font(.body.monospacedDigit())
                    .foregroundStyle(entry.isDone ? .lentoSecondary : .lentoText)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).foregroundStyle(.lentoText)
                    Text(detail).font(.subheadline).foregroundStyle(.lentoSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: entry.isDone ? "checkmark" : "play").font(.footnote.weight(.semibold)).foregroundStyle(.lentoAccent).accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(entry.isDone ? Text("Already done") : Text("Starts the session"))
    }

    private var title: String { entry.protocolID.flatMap { model.library[protocolID: $0]?.name.localized } ?? Copy.moment(entry.moment) }

    private var detail: String {
        let length = Copy.minutes(entry.minutes)
        if entry.isDone { return String(localized: "\(length), done") }
        return entry.wasMoved ? String(localized: "\(length), moved to fit your calendar") : length
    }
}

struct StorageNoticeView: View {
    var notice: StorageNotice

    var body: some View {
        Label {
            switch notice {
            case .temporary: Text("Your data couldn't be opened, so nothing new is saved right now. Restarting your device may help. We haven't deleted anything.")
            case .someUnreadable(let count): Text("\(count) entries couldn't be read. They are still stored, just not shown.")
            case .saveFailed: Text("The last change couldn't be saved. Please check that your device has free storage.")
            }
        } icon: { Image(systemName: "exclamationmark.circle") }
            .font(.subheadline)
            .foregroundStyle(.lentoCaution)
    }
}

/// What went into the recommendation, in plain words.
struct WhySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    var recommendation: SessionRecommendation

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(recommendation.reasons.prefix(4)), id: \.self) { reason in
                            Text(Copy.fact(reason)).font(.lentoVoiceSmall).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle("What we looked at")
                        Text(ContextSignal.allCases.filter(recommendation.signals.contains).map(Copy.signal).formatted(.list(type: .and)))
                        if recommendation.signals.contains(.calendar) { CalendarDetailsButton() }
                    }
                    if !recommendation.alternatives.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            SectionTitle("Also a good fit")
                            ForEach(recommendation.alternatives) { option in alternative(option) }
                        }
                    }
                    Text("lento. follows fixed rules based on what you tell it. The breathing techniques have been studied. This selection has not been clinically tested.")
                        .font(.subheadline)
                        .foregroundStyle(.lentoSecondary)
                }
                .padding(Spacing.gutter)
                .foregroundStyle(.lentoText)
            }
            .background(.lentoBackground)
            .navigationTitle("Why this?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder private func alternative(_ option: SessionRecommendation.Option) -> some View {
        if let item = model.library[protocolID: option.protocolID] {
            Button {
                dismiss()
                let configuration = SessionConfiguration(protocolID: option.protocolID, paceID: option.paceID, minutes: option.minutes, source: .recommendation)
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    router.start(configuration, model: model)
                }
            } label: {
                HStack(spacing: 16) {
                    BreathGlyph(pace: item.pace(option.paceID))
                    Text(item.name.localized)
                    Spacer()
                    Text(Copy.minutes(option.minutes)).foregroundStyle(.lentoSecondary)
                }
                .padding(.vertical, 12)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}
