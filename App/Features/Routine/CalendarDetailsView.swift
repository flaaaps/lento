import LentoCore
import SwiftUI

/// Opens the page below from wherever the calendar is mentioned.
struct CalendarDetailsButton: View {
    @State private var isOpen = false

    var body: some View {
        Button("See what lento. sees") { isOpen = true }
            .buttonStyle(QuietButtonStyle())
            .padding(.leading, -12)
            .accessibilityIdentifier("calendar-details")
            .sheet(isPresented: $isOpen) { CalendarDetailsView() }
    }
}

/// Every calendar entry lento. looks at, whether it counts, and what happens with it. Calendars can be switched off here.
struct CalendarDetailsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Lives only as long as this page.
    @State private var entries: [CalendarEntry]?
    @State private var calendars: [CalendarSource] = []
    @State private var showsCalendars: Bool?

    private var today: Date { model.calendar.startOfDay(for: model.now) }
    private var days: [DateInterval] {
        (0..<7).compactMap { model.calendar.date(byAdding: .day, value: $0, to: today) }.compactMap { model.calendar.dateInterval(of: .day, for: $0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("These are the entries lento. can see today and in the next six days.")
                        Text("Titles are only loaded for this page. lento. doesn't save them or use them for your plan, and nothing leaves your device.").foregroundStyle(.lentoSecondary)
                    }
                    VStack(alignment: .leading, spacing: 24) {
                        if !calendars.isEmpty { choice }
                        missing
                    }
                    if let entries {
                        if !calendars.isEmpty, !calendars.contains(where: model.isUsed) {
                            Text("All calendars are off, so lento. doesn't look at any appointments.").accessibilityIdentifier("calendar-all-off")
                        } else if entries.isEmpty {
                            Text("There's nothing in your calendar for these days.").accessibilityIdentifier("calendar-empty")
                        } else {
                            ForEach(days, id: \.start) { day in section(day, entries: entries.filter { $0.start < day.end && ($0.end > day.start || $0.start >= day.start) }) }
                        }
                    }
                    use
                }
                .padding(.horizontal, Spacing.gutter)
                .padding(.vertical, 12)
                .lentoPage()
            }
            .background(.lentoBackground)
            .foregroundStyle(.lentoText)
            .navigationTitle("Your calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(.lentoAccent)
        .task(id: today) {
            await load()
            for await _ in model.services.calendar.changes { await load() }
        }
    }

    private func load() async {
        calendars = model.calendars
        entries = await model.calendarEntries()
    }

    // MARK: Which calendars

    private var choice: some View {
        // A handful is easier to see than to unfold.
        DisclosureGroup(isExpanded: Binding(get: { showsCalendars ?? (calendars.count <= 6) }, set: { showsCalendars = $0 })) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(calendars) { calendar in
                    Toggle(isOn: Binding(get: { model.isUsed(calendar) }, set: { value in Task { await model.use(calendar, value); await load() } })) {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Circle().fill(calendar.color).frame(width: 9, height: 9).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(calendar.name)
                                if !calendar.account.isEmpty { Text(calendar.account).font(.subheadline).foregroundStyle(.lentoSecondary) }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    .padding(.trailing, 2)
                    .accessibilityIdentifier("calendar-toggle-\(calendar.id)")
                    Hairline()
                }
                Text("lento. doesn't read calendars that are off. New ones start switched on.").font(.subheadline).foregroundStyle(.lentoSecondary).padding(.top, 8)
            }
            .padding(.top, 8)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Calendars").font(.lentoTitle).foregroundStyle(.lentoText)
                Text("\(calendars.count(where: model.isUsed)) of \(calendars.count) on").font(.subheadline).foregroundStyle(.lentoSecondary)
            }
            .multilineTextAlignment(.leading)
        }
    }

    /// Google, Outlook and the rest come through iOS, so lento. needs no sign-in and no network of its own.
    private var missing: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 12) {
                Text("lento. sees every calendar that is set up on this device, including those from Google and Outlook.")
                Text("To add one, open the Settings app and go to Apps, Calendar, Calendar Accounts, Add Account. It then shows up here.").accessibilityIdentifier("calendar-missing-steps")
                Text("Calendars that others share with you on Google may need to be selected for syncing first.")
                if let help = URL(string: "https://support.google.com/calendar/answer/99358?co=GENIE.Platform%3DiOS") {
                    Link(destination: help) { Label("Instructions from Google", systemImage: "arrow.up.forward").frame(minHeight: 44) }.foregroundStyle(.lentoAccent)
                }
            }
            .foregroundStyle(.lentoSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        } label: {
            Text("Missing a calendar?").fontWeight(.medium).foregroundStyle(.lentoText).frame(minHeight: 44).accessibilityIdentifier("calendar-missing")
        }
    }

    // MARK: One day

    private func section(_ day: DateInterval, entries: [CalendarEntry]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(day.start == today ? String(localized: "Today") : day.start.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.lentoTitle)
                .accessibilityAddTraits(.isHeader)
            Text(summary(day)).font(.subheadline).foregroundStyle(.lentoSecondary)
            ForEach(entries) { entry in
                row(entry, on: day).padding(.vertical, 10)
                if entry.id != entries.last?.id { Hairline() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Taken from what planning uses, not counted again here.
    private func summary(_ day: DateInterval) -> String {
        let minutes = model.availability?.busyMinutes(on: day.start, calendar: model.calendar) ?? 0
        if minutes == 0 { return String(localized: "Nothing booked") }
        let booked = Copy.hours(minutes: minutes)
        return minutes >= model.library.rules.busyDayMinutes ? String(localized: "\(booked) booked, a full day") : String(localized: "\(booked) booked")
    }

    private func row(_ entry: CalendarEntry, on day: DateInterval) -> some View {
        let ignored = Copy.ignored(entry.treatment)
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Circle().fill(entry.color).frame(width: 9, height: 9).opacity(ignored == nil ? 1 : 0.45).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title.isEmpty ? String(localized: "No title") : entry.title).foregroundStyle(ignored == nil ? .lentoText : .lentoSecondary)
                Text([time(entry, on: day), entry.calendarName].filter { !$0.isEmpty }.joined(separator: ", ")).font(.subheadline).foregroundStyle(.lentoSecondary)
                if let ignored { Text(ignored).font(.subheadline).foregroundStyle(.lentoSecondary) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Only the part that falls on this day.
    private func time(_ entry: CalendarEntry, on day: DateInterval) -> String {
        if entry.treatment == .allDay { return String(localized: "All day") }
        let start = max(entry.start, day.start).formatted(date: .omitted, time: .shortened)
        let end = min(entry.end, day.end).formatted(date: .omitted, time: .shortened)
        return start == end ? start : "\(start) – \(end)"
    }

    // MARK: What it is for

    private var use: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("What lento. does with it")
            Text("Sessions from your routine keep \(Copy.hours(minutes: model.calendarBufferMinutes)) away from appointments. If there's no room, they move, or that day goes without.")
            Text("Suggestions fit into the time before your next appointment.")
            Text("From \(Copy.hours(minutes: model.library.rules.busyDayMinutes)) of appointments a day, suggestions stay short until the evening.")
            Text("Reminders before appointments only come if you turn them on.")
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
