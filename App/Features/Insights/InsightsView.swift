import Charts
import LentoCore
import SwiftUI

struct InsightsView: View {
    @Environment(AppModel.self) private var model
    @State private var range: InsightRange = .month
    @State private var trends = HealthTrends()
    @State private var showsHistory = false

    private var summary: InsightSummary {
        InsightEngine().summary(range: range, now: model.now, history: model.sessions, checkIns: model.checkIns, calendar: model.calendar)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    if model.sessions.isEmpty, model.checkIns.isEmpty { empty } else { content(summary) }
                }
                .padding(.horizontal, Spacing.gutter)
                .padding(.vertical, 12)
                .lentoPage()
            }
            .background(.lentoBackground)
            .foregroundStyle(.lentoText)
            .navigationTitle("Insights")
            .navigationDestination(isPresented: $showsHistory) { HistoryView() }
        }
        .task(id: "\(range)-\(model.preferences.readsHealth)") {
            trends = model.preferences.readsHealth ? await model.services.health.trends(days: range == .week ? 7 : 30, now: model.now, calendar: model.calendar) : HealthTrends()
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 16) {
            LentoMark(ringColor: .lentoAccent, pointColor: .lentoAccent).frame(width: 88).padding(.vertical, 24)
            Text("There's nothing here yet, and that's fine.").font(.lentoVoice)
            Text("After a few sessions you'll see when you take time to breathe and how it feels.").foregroundStyle(.lentoSecondary)
        }
        .accessibilityIdentifier("insights-empty")
    }

    @ViewBuilder private func content(_ summary: InsightSummary) -> some View {
        Picker("Period", selection: $range) {
            Text("Week").tag(InsightRange.week)
            Text("Month").tag(InsightRange.month)
            Text("All").tag(InsightRange.all)
        }
        .pickerStyle(.segmented)

        VStack(alignment: .leading, spacing: 20) {
            Text(headline(summary)).font(.lentoVoice).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("insights-headline")
            if !summary.practice.isEmpty { PracticeChart(summary: summary) }
        }
        if !summary.insights.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle("What stands out")
                ForEach(summary.insights, id: \.self) { Text(Copy.insight($0, library: model.library)).fixedSize(horizontal: false, vertical: true) }
            }
        }
        if summary.sessionCount > 0 {
            BarList(title: "When you practise", rows: DayPart.allCases.compactMap { part in summary.dayParts[part].map { (Copy.dayPart(part), $0) } })
            BarList(title: "What you choose", rows: summary.techniques.prefix(5).map { (model.library[protocolID: $0.protocolID]?.name.localized ?? $0.protocolID, $0.sessions) })
        }
        stress(summary)
        if !summary.feelings.isEmpty {
            BarList(title: "How sessions felt", rows: Feeling.allCases.compactMap { feeling in summary.feelings[feeling].map { (Copy.feeling(feeling), $0) } })
        }
        if summary.ratedAfterStress >= 3 {
            VStack(alignment: .leading, spacing: 14) {
                BarList(title: "When you started out stressed", rows: Feeling.allCases.compactMap { feeling in summary.feelingsAfterStress[feeling].map { (Copy.feeling(feeling), $0) } })
                Text("How you felt after \(summary.ratedAfterStress) sessions that followed a check-in of 4 or 5. This shows what you noted, not what caused it.").font(.footnote).foregroundStyle(.lentoSecondary)
            }
        }
        if model.preferences.readsHealth { HealthSection(trends: trends) }
        if !model.sessions.isEmpty {
            Button("All sessions") { showsHistory = true }.buttonStyle(QuietButtonStyle()).padding(.leading, -12).accessibilityIdentifier("all-sessions")
        }
    }

    private func headline(_ summary: InsightSummary) -> String {
        guard summary.sessionCount > 0 else { return String(localized: "No sessions in this period.") }
        return String(localized: "You made room for \(String(localized: "\(summary.sessionCount) sessions")), \(String(localized: "\(summary.minutes) minutes")) in total.")
    }

    @ViewBuilder private func stress(_ summary: InsightSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Stress, as you noted it")
            if summary.stress.count >= InsightEngine.minimumStressDays {
                StressChart(summary: summary)
                Text("The average of your check-ins per day. Days without one are left out.").font(.footnote).foregroundStyle(.lentoSecondary)
            } else {
                Text("A picture appears after check-ins on at least \(InsightEngine.minimumStressDays) days.").foregroundStyle(.lentoSecondary)
            }
        }
    }
}

// MARK: Charts. One series each, so one colour and no legend.

private struct PracticeChart: View {
    var summary: InsightSummary
    @State private var selected: Date?

    private var unit: Calendar.Component { summary.usesMonths ? .month : .day }
    private var chosen: InsightSummary.DayValue? { selected.flatMap { date in summary.practice.first { Calendar.current.isDate($0.day, equalTo: date, toGranularity: unit) } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(caption).font(.footnote).foregroundStyle(.lentoSecondary).contentTransition(.opacity)
            Chart(summary.practice) { entry in
                BarMark(x: .value("Day", entry.day, unit: unit), y: .value("Minutes", entry.value), width: .ratio(0.55))
                    .foregroundStyle(chosen == nil || chosen == entry ? Color.lentoAccent : Color.lentoAccent.opacity(0.35))
                    .cornerRadius(4)
                    .accessibilityLabel(entry.day.formatted(summary.usesMonths ? .dateTime.month(.wide).year() : .dateTime.day().month(.wide)))
                    .accessibilityValue(Text("\(Int(entry.value.rounded())) minutes"))
            }
            .chartXScale(domain: summary.interval.start...summary.interval.end)
            .chartXSelection(value: $selected)
            .modifier(QuietAxes())
            .frame(height: 170)
        }
    }

    private var caption: String {
        guard let chosen else { return summary.usesMonths ? String(localized: "Minutes per month") : String(localized: "Minutes per day") }
        let date = chosen.day.formatted(summary.usesMonths ? .dateTime.month(.wide).year() : .dateTime.day().month(.wide))
        return "\(date): \(Copy.minutes(Int(chosen.value.rounded())))"
    }
}

private struct StressChart: View {
    var summary: InsightSummary
    @State private var selected: Date?

    private var chosen: InsightSummary.DayValue? { selected.flatMap { date in summary.stress.min { abs($0.day.timeIntervalSince(date)) < abs($1.day.timeIntervalSince(date)) } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let chosen {
                Text(verbatim: "\(chosen.day.formatted(.dateTime.day().month(.wide))): \(chosen.value.formatted(.number.precision(.fractionLength(0...1))))").font(.footnote).foregroundStyle(.lentoSecondary)
            } else {
                Text("1 is calm, 5 is very stressed").font(.footnote).foregroundStyle(.lentoSecondary)
            }
            Chart(summary.stress) { entry in
                LineMark(x: .value("Day", entry.day, unit: .day), y: .value("Stress", entry.value))
                    .foregroundStyle(.lentoAccent)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                PointMark(x: .value("Day", entry.day, unit: .day), y: .value("Stress", entry.value))
                    .foregroundStyle(.lentoAccent)
                    .symbolSize(chosen == entry ? 110 : 50)
                    .accessibilityLabel(entry.day.formatted(.dateTime.day().month(.wide)))
                    .accessibilityValue(Text("Stress \(entry.value.formatted(.number.precision(.fractionLength(0...1)))) of 5"))
            }
            .chartYScale(domain: 0.7...5.3)
            .chartXScale(domain: summary.interval.start...summary.interval.end)
            .chartXSelection(value: $selected)
            .modifier(QuietAxes(yValues: [1, 3, 5]))
            .frame(height: 170)
        }
    }
}

private struct QuietAxes: ViewModifier {
    var yValues: [Int]?

    func body(content: Content) -> some View {
        content
            .chartXAxis {
                AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) { _ in AxisValueLabel().foregroundStyle(.lentoSecondary) }
            }
            .chartYAxis {
                if let yValues {
                    AxisMarks(position: .leading, values: yValues) { _ in grid }
                } else {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in grid }
                }
            }
            // Axis labels only. Everything a chart says is also written as text that grows without limit.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @AxisMarkBuilder private var grid: some AxisMark {
        AxisGridLine(stroke: StrokeStyle(lineWidth: 1)).foregroundStyle(.lentoBorder)
        AxisValueLabel().foregroundStyle(.lentoSecondary)
    }
}

/// Counts with their label and value written out.
private struct BarList: View {
    var title: LocalizedStringKey
    var rows: [(label: String, count: Int)]

    var body: some View {
        let top = max(1, rows.map(\.count).max() ?? 1)
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title)
            ForEach(rows, id: \.label) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(row.label)
                        Spacer()
                        Text(row.count, format: .number).monospacedDigit().foregroundStyle(.lentoSecondary)
                    }
                    GeometryReader { proxy in
                        UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4, style: .continuous).fill(.lentoAccent).frame(width: max(4, proxy.size.width * Double(row.count) / Double(top)))
                    }
                    .frame(height: 8)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct HealthSection: View {
    var trends: HealthTrends

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionTitle("From Apple Health")
            if trends.isEmpty {
                Text("No values to show. Either there are none for this period or reading isn't allowed. iOS doesn't tell apps which.").foregroundStyle(.lentoSecondary)
            } else {
                line("Resting heart rate, beats per minute", trends.restingHeartRate)
                line("Heart rate variability, milliseconds", trends.heartRateVariability)
                line("Sleep, hours", trends.sleepHours)
                Text("These values depend on sleep, movement, health, and how they were measured. They are not a stress score, and lento. doesn't use heart data for recommendations.").font(.footnote).foregroundStyle(.lentoSecondary)
            }
        }
    }

    @ViewBuilder private func line(_ title: LocalizedStringKey, _ samples: [HealthSample]) -> some View {
        if samples.count >= 2 {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.subheadline)
                Chart(samples) { sample in
                    LineMark(x: .value("Day", sample.day, unit: .day), y: .value("Value", sample.value)).foregroundStyle(.lentoAccent).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                    PointMark(x: .value("Day", sample.day, unit: .day), y: .value("Value", sample.value)).foregroundStyle(.lentoAccent).symbolSize(50)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .modifier(QuietAxes())
                .frame(height: 120)
            }
        }
    }
}

/// Every session as text. Also the table behind the charts.
struct HistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            ForEach(model.sessions.sorted { $0.startedAt > $1.startedAt }) { session in
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.library[protocolID: session.protocolID]?.name.localized ?? session.protocolID)
                    Text("\(session.startedAt.formatted(date: .abbreviated, time: .shortened)), \(length(session))").font(.subheadline).foregroundStyle(.lentoSecondary)
                    if let feelings = session.feedback?.feelings, !feelings.isEmpty {
                        Text(Feeling.allCases.filter(feelings.contains).map(Copy.feeling).formatted(.list(type: .and, width: .narrow))).font(.subheadline).foregroundStyle(.lentoSecondary)
                    }
                }
                .listRowBackground(Color.lentoSurface)
            }
            .onDelete { offsets in
                let sorted = model.sessions.sorted { $0.startedAt > $1.startedAt }
                offsets.forEach { model.delete(sorted[$0]) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(.lentoBackground)
        .navigationTitle("All sessions")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func length(_ session: CompletedSession) -> String {
        Duration.seconds(session.completedSeconds).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
    }
}
