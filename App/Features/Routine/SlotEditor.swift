import LentoCore
import SwiftUI

struct SlotEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var slot: RoutineSlot

    private enum DayChoice: Hashable { case everyDay, workdays, freeDays, custom }
    private var isNew: Bool { !model.document.routine.slots.contains { $0.id == slot.id } }

    var body: some View {
        NavigationStack {
            LentoForm {
                Section {
                    Picker("Moment", selection: $slot.moment) { ForEach(RoutineMoment.allCases, id: \.self) { Text(Copy.moment($0)).tag($0) } }
                    DatePicker("Time", selection: $slot.time.date, displayedComponents: .hourAndMinute)
                    Picker("Length", selection: $slot.minutes) { ForEach([1, 2, 3, 5, 10, 15], id: \.self) { Text(Copy.minutes($0)).tag($0) } }
                }
                Section {
                    Picker("Days", selection: dayChoice) {
                        Text("Every day").tag(DayChoice.everyDay)
                        Text("Workdays").tag(DayChoice.workdays)
                        Text("Days off").tag(DayChoice.freeDays)
                        Text("Choose days").tag(DayChoice.custom)
                    }
                    if case .custom(let days) = slot.days { WeekdayPicker(selection: Binding(get: { days }, set: { slot.days = .custom($0) })) }
                }
                Section {
                    Picker("Technique", selection: $slot.protocolID) {
                        Text("Let lento. choose").tag(String?.none)
                        ForEach(model.library.protocols) { Text($0.name.localized).tag(String?.some($0.id)) }
                    }
                    Picker("Room to move", selection: $slot.flexibilityMinutes) {
                        Text("Exact time").tag(0)
                        ForEach([15, 20, 30, 45, 60], id: \.self) { Text("± \($0) min").tag($0) }
                    }
                } footer: {
                    Text("With your calendar connected, the session can shift by this much to avoid appointments.")
                }
                if !isNew {
                    Button("Delete session", role: .destructive) {
                        model.update { document in document.routine.slots.removeAll { $0.id == slot.id } }
                        dismiss()
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(.lentoBackground)
            .navigationTitle(isNew ? "New session" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(slot.days == .custom([])).accessibilityIdentifier("save-slot") }
            }
        }
    }

    private var dayChoice: Binding<DayChoice> {
        Binding {
            switch slot.days {
            case .everyDay: .everyDay
            case .workdays: .workdays
            case .freeDays: .freeDays
            case .custom: .custom
            }
        } set: { choice in
            switch choice {
            case .everyDay: slot.days = .everyDay
            case .workdays: slot.days = .workdays
            case .freeDays: slot.days = .freeDays
            case .custom: slot.days = .custom(Set(Weekday.allCases.filter { slot.days.includes($0, schedule: model.profile.schedule) }))
            }
        }
    }

    private func save() {
        // Techniques have their own limits. The session keeps to them.
        if let id = slot.protocolID, let item = model.library[protocolID: id] { slot.minutes = min(item.durations.customMax, max(item.durations.customMin, slot.minutes)) }
        model.update { document in
            if let index = document.routine.slots.firstIndex(where: { $0.id == slot.id }) { document.routine.slots[index] = slot } else { document.routine.slots.append(slot) }
        }
        dismiss()
    }
}

struct WeekdayPicker: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: Set<Weekday>

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Weekday.ordered(calendar: model.calendar), id: \.self) { day in
                let isOn = selection.contains(day)
                Button { if isOn { selection.remove(day) } else { selection.insert(day) } } label: {
                    Text(Copy.weekday(day, calendar: model.calendar))
                        .font(.footnote.weight(isOn ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(isOn ? .lentoOnAction : .lentoText)
                        .background(isOn ? Color.lentoAction : .clear, in: .rect(cornerRadius: 12, style: .continuous))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.weekdayName(day, calendar: model.calendar))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

struct ReminderSettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        LentoForm {
            Section {
                Toggle("Reminders", isOn: Binding(get: { model.preferences.notifications.isEnabled && model.reminderPermission != .denied }, set: toggle)).accessibilityIdentifier("reminders-toggle")
            } footer: {
                if model.reminderPermission == .denied {
                    Text("Notifications are turned off for lento. in iOS Settings.")
                } else {
                    Text("Quiet, without sound, and never about stress or health on your lock screen.")
                }
            }
            if model.reminderPermission == .denied {
                Button("Open Settings") { URL(string: UIApplication.openSettingsURLString).map { openURL($0) } }
            }
            if model.preferences.notifications.isEnabled {
                Section("Which ones") {
                    ForEach(ReminderKind.allCases, id: \.self) { kind in
                        Toggle(Copy.reminderKind(kind), isOn: Binding(
                            get: { model.preferences.notifications.kinds.contains(kind) },
                            set: { value in edit { if value { $0.kinds.insert(kind) } else { $0.kinds.remove(kind) } } }
                        ))
                        .disabled(kind == .beforeMeeting && !model.preferences.usesCalendar)
                    }
                }
                Section {
                    Stepper("Up to \(model.preferences.notifications.maxPerDay) a day", value: binding(\.maxPerDay), in: 1...5)
                    DatePicker("Quiet from", selection: binding(\.quietStart).date, displayedComponents: .hourAndMinute)
                    DatePicker("Quiet until", selection: binding(\.quietEnd).date, displayedComponents: .hourAndMinute)
                    Picker("“Later” means", selection: binding(\.snoozeMinutes)) { ForEach([5, 15, 30, 60], id: \.self) { Text("in \($0) min").tag($0) } }
                }
                Section {
                    if let until = model.preferences.notifications.pausedUntil, until > model.now {
                        LabeledContent("Paused until", value: until.formatted(date: .abbreviated, time: .omitted))
                        Button("Resume now") { edit { $0.pausedUntil = nil } }
                    } else {
                        Button("Pause until tomorrow") { pause(days: 1) }
                        Button("Pause for a week") { pause(days: 7) }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(.lentoBackground)
        .tint(.lentoAccent)
        .navigationTitle("Reminders")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggle(_ value: Bool) {
        if value { Task { _ = await model.enableReminders() } } else { edit { $0.isEnabled = false } }
    }

    private func pause(days: Int) {
        let date = model.calendar.date(byAdding: .day, value: days, to: model.calendar.startOfDay(for: model.now))
        edit { $0.pausedUntil = date }
    }

    private func edit(_ change: (inout NotificationPreferences) -> Void) { model.update { change(&$0.preferences.notifications) } }

    private func binding<T>(_ path: WritableKeyPath<NotificationPreferences, T>) -> Binding<T> {
        Binding(get: { model.preferences.notifications[keyPath: path] }, set: { value in edit { $0[keyPath: path] = value } })
    }
}
