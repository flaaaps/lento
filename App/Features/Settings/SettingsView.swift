import LentoCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            LentoForm {
                Section {
                    TextField("Your name (optional)", text: binding(\.profile.name)).textContentType(.givenName).submitLabel(.done)
                    NavigationLink("Goals and experience") { ProfileSettings() }
                    NavigationLink("Your usual day") { LentoForm { ScheduleFields() }.lentoForm("Your usual day") }
                }
                Section {
                    NavigationLink("Sound and haptics") { LentoForm { GuidanceControls(guidance: binding(\.preferences.guidance)) }.lentoForm("Sound and haptics") }
                    NavigationLink("Reminders") { ReminderSettingsView() }
                    Picker("Appearance", selection: binding(\.preferences.appearance)) {
                        Text("Like the system").tag(AppearancePreference.system)
                        Text("Light").tag(AppearancePreference.light)
                        Text("Dark").tag(AppearancePreference.dark)
                    }
                    Button("Language") { URL(string: UIApplication.openSettingsURLString).map { openURL($0) } }
                }
                Section {
                    GentleToggle()
                    NavigationLink("Safety") { SafetyPage() }
                }
                Section {
                    NavigationLink("Apple Health") { HealthSettings() }
                    NavigationLink("Calendar") { LentoForm { CalendarConnection() }.lentoForm("Calendar") }
                    NavigationLink("Privacy and your data") { DataSettings() }.accessibilityIdentifier("open-data")
                }
                Section { NavigationLink("About lento.") { AboutView() } }
            }
            .lentoForm("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationBackground(.lentoBackground)
        .preferredColorScheme(model.preferences.appearance == .system ? nil : model.preferences.appearance == .dark ? .dark : .light)
    }

    private func binding<T>(_ path: WritableKeyPath<UserDocument, T>) -> Binding<T> { model.binding(path) }
}

extension AppModel {
    func binding<T>(_ path: WritableKeyPath<UserDocument, T>) -> Binding<T> {
        Binding(get: { self.document[keyPath: path] }, set: { value in self.update { $0[keyPath: path] = value } })
    }
}

extension View {
    func lentoForm(_ title: LocalizedStringKey) -> some View {
        scrollContentBackground(.hidden).background(.lentoBackground).tint(.lentoAccent).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

struct ProfileSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        LentoForm {
            Section("What would you like?") {
                ForEach(UserGoal.allCases) { goal in
                    Toggle(Copy.goal(goal), isOn: Binding(
                        get: { model.profile.goals.contains(goal) },
                        set: { value in model.update { if value { $0.profile.goals.insert(goal) } else { $0.profile.goals.remove(goal) } } }
                    ))
                }
            }
            Section {
                Picker("Experience", selection: model.binding(\.profile.experience)) { ForEach(ExperienceLevel.allCases, id: \.self) { Text(Copy.experience($0)).tag($0) } }
                Picker("Usual length", selection: model.binding(\.profile.preferredMinutes)) { ForEach([1, 2, 3, 5, 10], id: \.self) { Text(Copy.minutes($0)).tag($0) } }
            }
        }
        .lentoForm("Goals and experience")
    }
}

/// Shared by onboarding and settings.
struct ScheduleFields: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            DatePicker("Get up", selection: time(\.wake), displayedComponents: .hourAndMinute)
            DatePicker("Go to bed", selection: time(\.bed), displayedComponents: .hourAndMinute)
        }
        Section {
            Toggle("My days vary a lot", isOn: field(\.isFlexible))
            VStack(alignment: .leading, spacing: 10) {
                Text("Workdays").font(.headline)
                WeekdayPicker(selection: field(\.workdays))
            }
            if !model.profile.schedule.isFlexible {
                DatePicker("Work or study starts", selection: time(\.workStart), displayedComponents: .hourAndMinute)
                DatePicker("Work or study ends", selection: time(\.workEnd), displayedComponents: .hourAndMinute)
            }
            Toggle("Regular break", isOn: Binding(
                get: { !model.profile.schedule.breaks.isEmpty },
                set: { value in edit { $0.breaks = value ? [TimeOfDay(12, 30)] : [] } }
            ))
            if let first = model.profile.schedule.breaks.first {
                DatePicker("Break at", selection: Binding(get: { first }, set: { value in edit { $0.breaks = [value] } }).date, displayedComponents: .hourAndMinute)
            }
        }
        Section {
            Flow {
                ForEach([DayPart.morning, .midday, .afternoon, .evening], id: \.self) { part in
                    Choice(title: Copy.dayPart(part), isOn: model.profile.schedule.preferredParts.contains(part)) {
                        edit { if $0.preferredParts.contains(part) { $0.preferredParts.remove(part) } else { $0.preferredParts.insert(part) } }
                    }
                }
            }
        } header: { Text("Best times for a pause").font(.headline).foregroundStyle(.lentoText) }
    }

    private func edit(_ change: (inout DailySchedule) -> Void) {
        model.update {
            change(&$0.profile.schedule)
            $0.profile.schedule.isConfirmed = true
        }
    }

    private func field<T>(_ path: WritableKeyPath<DailySchedule, T>) -> Binding<T> {
        Binding(get: { model.profile.schedule[keyPath: path] }, set: { value in edit { $0[keyPath: path] = value } })
    }

    private func time(_ path: WritableKeyPath<DailySchedule, TimeOfDay>) -> Binding<Date> { field(path).date }
}

struct HealthSettings: View {
    @Environment(AppModel.self) private var model
    @State private var savingRefused = false

    var body: some View {
        LentoForm {
            if model.services.health.isAvailable {
                Section {
                    Toggle("Save sessions as Mindful Minutes", isOn: Binding(get: { model.preferences.savesMindfulMinutes }, set: setSaving))
                } footer: {
                    Text(savingRefused ? "Saving isn't allowed yet. You can change that in the Health app under Sharing." : "Finished sessions then show up in the Health app.")
                }
                Section {
                    Toggle("Show heart rate and sleep in Insights", isOn: Binding(get: { model.preferences.readsHealth }, set: setReading))
                } footer: {
                    Text("Reads resting heart rate, heart rate variability and sleep. The values are shown, not stored. After a short night, lento. leans towards lighter sessions. Heart data never changes a recommendation.")
                }
            } else {
                Text("Apple Health isn't available on this device.")
            }
        }
        .lentoForm("Apple Health")
    }

    private func setSaving(_ value: Bool) {
        guard value else { return model.update { $0.preferences.savesMindfulMinutes = false } }
        Task {
            let allowed = await model.services.health.requestSaving()
            savingRefused = !allowed
            model.update { $0.preferences.savesMindfulMinutes = allowed }
        }
    }

    private func setReading(_ value: Bool) {
        Task {
            if value { await model.services.health.requestReading() }
            model.update { $0.preferences.readsHealth = value }
            await model.synchronise()
        }
    }
}

struct DataSettings: View {
    private enum Message: Hashable { case imported(Int), importFailed, newerVersion, exportFailed, deleteFailed }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var export: ExportFile?
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var asksToDelete = false
    @State private var message: Message?

    var body: some View {
        LentoForm {
            Section {
                Text("Everything you enter stays on this device. There is no account, no tracking and no server.")
                Text("If you back up your device, the backup includes lento.").foregroundStyle(.lentoSecondary)
            }
            Section {
                fact("Your answers and sessions", "Stored on this device to shape your recommendations.")
                fact("Calendar", "Read only while in use. Just start and end times, never stored.")
                fact("Apple Health", "Shown in Insights if you turn it on, never stored by lento.")
            } header: { Text("What lento. knows") }
            Section {
                Button("Export my data") { startExport() }.accessibilityIdentifier("export-data")
                Button("Import data") { isImporting = true }
            } footer: {
                Text("The export is a readable file that includes how you felt. Keep it somewhere private.")
            }
            Section {
                Button("Delete all data", role: .destructive) { asksToDelete = true }.accessibilityIdentifier("delete-data")
            } footer: {
                Text("Mindful Minutes already saved to Apple Health stay there. You can delete them in the Health app.")
            }
            if let message { Section { Text(text(message)).foregroundStyle(.lentoCaution) } }
        }
        .lentoForm("Privacy and your data")
        .confirmationDialog("Delete everything?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) { delete() }
        } message: { Text("Your sessions, check-ins, routine and settings will be gone. This can't be undone.") }
        .fileExporter(isPresented: $isExporting, document: export, contentType: .json, defaultFilename: "lento-export") { _ in export = nil }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in importFile(result) }
    }

    private func fact(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            Text(text).font(.subheadline).foregroundStyle(.lentoSecondary)
        }
    }

    private func text(_ message: Message) -> String {
        switch message {
        case .imported(let count): String(localized: "Imported \(count) sessions.")
        case .importFailed: String(localized: "This file couldn't be read. Nothing was changed.")
        case .newerVersion: String(localized: "This file comes from a newer version of lento. Please update first.")
        case .exportFailed: String(localized: "The export didn't work. Please try again.")
        case .deleteFailed: String(localized: "Your data couldn't be deleted. Please try again.")
        }
    }

    private func startExport() {
        do {
            export = ExportFile(data: try model.exportData())
            isExporting = true
        } catch { message = .exportFailed }
    }

    private func importFile(_ result: Result<URL, any Error>) {
        guard case .success(let url) = result else { return }
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        do { message = .imported(try model.importData(Data(contentsOf: url))) } catch StorageError.newerVersion { message = .newerVersion } catch { message = .importFailed }
    }

    private func delete() {
        Task { do { try await model.deleteEverything() } catch { message = .deleteFailed } }
    }
}

/// SwiftUI writes documents on a background thread.
nonisolated struct ExportFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct AboutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(spacing: 20) {
                    LentoMark().frame(width: 180)
                    Wordmark()
                    Text(verbatim: "Find your rhythm.").foregroundStyle(.lentoOnStageSecondary)
                }
                .foregroundStyle(.lentoOnStage)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .background(.lentoStage, in: .rect(cornerRadius: 28, style: .continuous))
                Text("Lento is a musical term for a slow tempo. The app helps you find a pace that suits you.")
                Text("lento. follows fixed rules based on what you tell it. The breathing techniques have been studied. This selection has not been clinically tested.")
                Text(Copy.review(model.library.safety.reviewStatus))
                Text("All sounds and graphics were made for lento.")
                Text("Version \(version), content \(model.library.contentVersion)").font(.footnote).foregroundStyle(.lentoSecondary)
            }
            .padding(Spacing.gutter)
            .lentoPage()
        }
        .background(.lentoBackground)
        .foregroundStyle(.lentoText)
        .navigationTitle("About lento.")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
}
