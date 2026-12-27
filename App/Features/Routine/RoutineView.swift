import LentoCore
import SwiftUI

struct RoutineView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedDay: Date?
    @State private var editing: RoutineSlot?
    @State private var showsReminders = false

    private var days: [Date] {
        let start = model.calendar.startOfDay(for: model.now)
        return (0..<7).compactMap { model.calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private var day: Date { selectedDay ?? days[0] }
    private func sessions(on day: Date) -> [ScheduledSession] { model.plan.filter { model.calendar.isDate($0.date, inSameDayAs: day) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    week
                    routine
                    reminders
                    calendar
                }
                .padding(.horizontal, Spacing.gutter)
                .padding(.vertical, 12)
                .lentoPage()
            }
            .background(.lentoBackground)
            .foregroundStyle(.lentoText)
            .navigationTitle("Routine")
            .sheet(item: $editing) { SlotEditor(slot: $0) }
            .navigationDestination(isPresented: $showsReminders) { ReminderSettingsView() }
        }
    }

    // MARK: The next seven days, as they would really happen

    private var week: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { date in
                    let isSelected = date == day
                    let count = sessions(on: date).count
                    Button { selectedDay = date } label: {
                        VStack(spacing: 8) {
                            Text(date.formatted(.dateTime.weekday(.narrow))).font(.footnote).foregroundStyle(.lentoSecondary)
                            Text(date.formatted(.dateTime.day()))
                                .font(.body.monospacedDigit().weight(isSelected ? .semibold : .regular))
                                .frame(width: 38, height: 38)
                                .foregroundStyle(isSelected ? .lentoOnAction : .lentoText)
                                .background(isSelected ? Color.lentoAction : .clear, in: .circle)
                            HStack(spacing: 3) {
                                ForEach(0..<max(1, min(3, count)), id: \.self) { _ in Circle().fill(count == 0 ? Color.clear : .lentoAccent).frame(width: 5, height: 5) }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .accessibilityValue(Text("\(count) sessions"))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            // Seven columns cannot grow without limit. The chosen day is written out below in full size.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            let entries = sessions(on: day)
            if entries.isEmpty {
                Text(model.document.routine.slots.isEmpty ? "Nothing planned. You can breathe whenever you like." : "No session fits this day. That's fine.")
                    .foregroundStyle(.lentoSecondary)
                    .padding(.vertical, 8)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(entries) { entry in
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        Text(entry.date.formatted(date: .omitted, time: .shortened)).font(.body.monospacedDigit())
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.protocolID.flatMap { model.library[protocolID: $0]?.name.localized } ?? Copy.moment(entry.moment))
                            Text(entry.wasMoved ? String(localized: "\(Copy.minutes(entry.minutes)), moved to fit your calendar") : Copy.minutes(entry.minutes)).font(.subheadline).foregroundStyle(.lentoSecondary)
                        }
                        Spacer()
                        if entry.isDone { Image(systemName: "checkmark").foregroundStyle(.lentoAccent).accessibilityLabel(Text("Done")) }
                    }
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: The rules behind it

    private var routine: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionTitle("Your sessions")
            ForEach(model.document.routine.slots.sorted { $0.time < $1.time }) { slot in
                HStack(spacing: 12) {
                    Button { editing = slot } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(Copy.moment(slot.moment)), \(Copy.time(slot.time, calendar: model.calendar))")
                            Text("\(Copy.days(slot.days, calendar: model.calendar)), \(Copy.minutes(slot.minutes))").font(.subheadline).foregroundStyle(.lentoSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Edit"))
                    .accessibilityIdentifier("edit-slot-\(slot.moment.rawValue)")
                    Toggle(isOn: Binding(get: { slot.isEnabled }, set: { value in change(slot) { $0.isEnabled = value } })) { Text(Copy.moment(slot.moment)) }
                        .labelsHidden()
                        .tint(.lentoAccent)
                }
                .padding(.vertical, 10)
                Hairline()
            }
            Button { editing = RoutineSlot(moment: .pause, days: .everyDay, time: TimeOfDay(15), minutes: model.profile.preferredMinutes) } label: { Label("Add a session", systemImage: "plus") }
                .buttonStyle(QuietButtonStyle())
                .padding(.leading, -12)
                .accessibilityIdentifier("add-slot")
        }
    }

    private func change(_ slot: RoutineSlot, _ edit: (inout RoutineSlot) -> Void) {
        model.update { document in
            guard let index = document.routine.slots.firstIndex(where: { $0.id == slot.id }) else { return }
            edit(&document.routine.slots[index])
        }
    }

    // MARK: Reminders and calendar

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Reminders")
            Button { showsReminders = true } label: {
                HStack {
                    Text(reminderSummary).foregroundStyle(.lentoSecondary).multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.lentoSecondary).accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("open-reminders")
        }
    }

    private var reminderSummary: String {
        let preferences = model.preferences.notifications
        guard preferences.isEnabled else { return String(localized: "Off. Your plan works without them.") }
        if let until = preferences.pausedUntil, until > model.now { return String(localized: "Paused until \(until.formatted(date: .abbreviated, time: .omitted))") }
        return String(localized: "Up to \(preferences.maxPerDay) a day, quiet from \(Copy.time(preferences.quietStart, calendar: model.calendar)) to \(Copy.time(preferences.quietEnd, calendar: model.calendar))")
    }

    private var calendar: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Calendar")
            CalendarConnection()
        }
    }
}

/// Explains first, asks second, and offers another way if the answer is no.
struct CalendarConnection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.preferences.usesCalendar, model.calendarPermission == .granted {
                let readsAny = model.preferences.excludedCalendars.isEmpty || model.calendars.contains(where: model.isUsed)
                Text(readsAny ? "Sessions move around your appointments." : "All calendars are off, so lento. doesn't look at any appointments.").foregroundStyle(.lentoSecondary)
                CalendarDetailsButton()
                Button("Stop using the calendar") { model.disconnectCalendar() }.buttonStyle(QuietButtonStyle()).padding(.leading, -12)
            } else if model.calendarPermission == .denied {
                Text("lento. has no calendar access. Sessions stay at the times you set, and you can give each one some room to move.").foregroundStyle(.lentoSecondary).accessibilityIdentifier("calendar-denied")
                Button("Open Settings") { URL(string: UIApplication.openSettingsURLString).map { openURL($0) } }.buttonStyle(QuietButtonStyle()).padding(.leading, -12)
            } else {
                Text("lento. can find free moments between your appointments. iOS asks for full access, but we only look at when you're busy. Titles are only shown to you, places and guests aren't used, and nothing leaves your device.").foregroundStyle(.lentoSecondary)
                Button("Connect calendar") { Task { _ = await model.connectCalendar() } }.buttonStyle(QuietButtonStyle()).padding(.leading, -12).accessibilityIdentifier("connect-calendar")
            }
        }
    }
}
