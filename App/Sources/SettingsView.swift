import SwiftUI
import SudokuGame
import UniformTypeIdentifiers

/// Settings (mockups ios-7 and ios-14): the daily reminder, the game rules and feel, the
/// progress file (Your data) as in the web and Android game, and "Ad privacy choices" where
/// Google's consent rules ask for it (the privacy policy points to it).
/// How to play, the tip jar, rating, the web game and the iCloud switch are on the Me list.
/// Every row has a line icon in an accent square; switches are accent-tinted.
struct SettingsView: View {
    @Bindable var app: AppModel
    var router: Router
    @AppStorage(Reminders.enabledKey) private var reminderOn = false
    @AppStorage(Reminders.minutesKey) private var reminderMinutes = Reminders.defaultMinutes
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("pureBlack") private var pureBlack = false
    @State private var notificationsAllowed: Bool?
    @State private var askReminder = false
    @State private var importing = false
    @State private var imported: Bool?
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase


    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Settings")
                    .font(.syne(.extraBold, size: 44, relativeTo: .largeTitle))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 8)

                section("Reminder") {
                    toggleRow("bell", "Daily reminder", "A nudge for the daily puzzle", isOn: Binding(
                        get: { reminderOn },
                        set: { on in
                            if on { askReminder = true } else { reminderOn = false; app.rescheduleReminders() }
                        }))
                    if reminderOn {
                        Divider().overlay(Color.line)
                        row("clock", "Time") {
                            DatePicker("Time", selection: timeBinding, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }
                }
                if reminderOn && notificationsAllowed == false {
                    HStack(spacing: 4) {
                        Text("Notifications are off for Sudoku.")
                        Button("Open Settings") { openSettings() }
                            .buttonStyle(.borderless)
                    }
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .padding(.horizontal, 6)
                }

                section("Game") {
                    toggleRow("checkmark.circle", "Show mistakes", "Wrong numbers turn red", isOn: $app.settings.autoCheck)
                    divider
                    toggleRow("exclamationmark.circle", "Mistake limit", "Game over after 3", isOn: $app.settings.mistakeLimit)
                        .disabled(!app.settings.autoCheck)
                    divider
                    toggleRow("eye", "Highlight area", "Row, column and box", isOn: $app.settings.highlightArea)
                    divider
                    toggleRow("square.on.square", "Highlight same numbers", nil, isOn: $app.settings.highlightSame)
                    divider
                    toggleRow("exclamationmark.triangle", "Highlight clashes", "Same number twice in a unit", isOn: $app.settings.highlightDup)
                    divider
                    toggleRow("eraser", "Auto-remove notes", "When a number goes in", isOn: $app.settings.autoNotes)
                    divider
                    toggleRow("timer", "Timer", nil, isOn: $app.settings.timer)
                }

                section("Feel") {
                    toggleRow("waveform", "Sound effects", nil, isOn: $app.settings.sound)
                    divider
                    toggleRow("iphone.radiowaves.left.and.right", "Haptics", nil, isOn: $app.settings.haptics)
                    divider
                    row("moon", "Appearance") {
                        Menu {
                            Picker("Appearance", selection: $appearance) {
                                Text("System").tag("system")
                                Text("Light").tag("light")
                                Text("Dark").tag("dark")
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(appearanceTitle)
                                Image(systemName: "chevron.up.chevron.down").font(.caption)
                            }
                            .foregroundStyle(Color.textSecondary)
                        }
                    }
                    if appearance != "light" {
                        divider
                        toggleRow("circle.lefthalf.filled", "Pure black", "Everything black in dark mode, for OLED screens", isOn: $pureBlack)
                    }
                    divider
                    Button { openSettings() } label: {
                        rowContent("globe", "Language", "Opens Sudoku in the Settings app") {
                            HStack(spacing: 4) {
                                Text(currentLanguage)
                                Image(systemName: "arrow.up.forward.square").font(.caption)
                            }
                            .foregroundStyle(Color.textSecondary)
                        }
                    }
                    .buttonStyle(.plain)
                }

                section("Your data") {
                    ShareLink(item: ProgressFile(data: app.progressFile()),
                              preview: SharePreview("Sudoku progress")) {
                        rowContent("square.and.arrow.up", "Export progress", "A file to keep or open on another device") {
                            chevron
                        }
                    }
                    .buttonStyle(.plain)
                    divider
                    Button { importing = true } label: {
                        rowContent("square.and.arrow.down", "Import progress", "Adds a file's games to the ones here") {
                            chevron
                        }
                    }
                    .buttonStyle(.plain)
                }
                Text("The same file works in the web and Android game.")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .padding(.horizontal, 6)

                if AdsManager.shared.privacyOptionsRequired {
                    section("Privacy") {
                        Button {
                            Task { await AdsManager.shared.presentPrivacyOptions() }
                        } label: {
                            rowContent("hand.raised", "Ad privacy choices", "Review or change your consent for ads") {
                                chevron
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(.appBackground)
        .navigationBarTitleDisplayMode(.inline)
        .tint(.accentColor)
        .sheet(isPresented: $askReminder) {
            ReminderAsk(time: Reminders.timeText(reminderMinutes)) {
                askReminder = false
                Task {
                    let allowed = await Reminders.requestPermission()
                    notificationsAllowed = allowed
                    reminderOn = true
                    app.rescheduleReminders()
                }
            } onCancel: {
                askReminder = false
            }
            .presentationDetents([.height(360)])
            .presentationCornerRadius(32)
            .sheetBackground()
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url) { imported = app.importProgress(data) } else { imported = false }
        }
        .alert(imported == true ? Text("Progress imported") : Text("That file isn't a Sudoku save"),
               isPresented: Binding(get: { imported != nil }, set: { if !$0 { imported = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            if imported == true { Text("Its games, stats and daily puzzles are now part of yours.") }
        }
        .onChange(of: appearance) { app.appearanceChanged() }
        .task(id: scenePhase) { notificationsAllowed = await Reminders.authorization() }
    }

    // MARK: Rows

    private var divider: some View { Divider().overlay(Color.line).padding(.leading, 66) }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.textSecondary)
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.bold)).tracking(2)
                .textCase(.uppercase)
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 6)
                .padding(.top, 14)
            VStack(spacing: 0) { content() }
                .cardBackground(cornerRadius: 24)
        }
    }

    private func rowContent(_ icon: String, _ title: LocalizedStringKey, _ note: LocalizedStringKey?,
                            @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 14) {
            IconTile(systemName: icon, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                if let note { Text(note).font(.footnote).foregroundStyle(Color.textSecondary) }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 60)
        .contentShape(.rect)
    }

    private func row(_ icon: String, _ title: LocalizedStringKey, @ViewBuilder trailing: () -> some View) -> some View {
        rowContent(icon, title, nil, trailing: trailing)
    }

    private func toggleRow(_ icon: String, _ title: LocalizedStringKey, _ note: LocalizedStringKey?, isOn: Binding<Bool>) -> some View {
        rowContent(icon, title, note) {
            Toggle("", isOn: isOn).labelsHidden()
        }
        .accessibilityElement(children: .combine)
    }

    private var timeBinding: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now) ?? .now
        } set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            reminderMinutes = (c.hour ?? 20) * 60 + (c.minute ?? 30)
            app.rescheduleReminders()
        }
    }

    private var appearanceTitle: LocalizedStringKey {
        switch appearance {
        case "light": "Light"
        case "dark": "Dark"
        default: "System"
        }
    }

    private var currentLanguage: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale.current.localizedString(forLanguageCode: code)?.capitalized(with: .current) ?? code
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

/// "A daily nudge?" (mockup ios-13): says what the reminder does before iOS asks for permission.
private struct ReminderAsk: View {
    var time: String
    var onContinue: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            IconTile(systemName: "bell", size: 56)
            Text("A daily nudge?")
                .font(.syne(.extraBold, size: 30, relativeTo: .title))
            Text("Once a day at \(time), only if you haven't played the daily puzzle yet. Next, iOS asks if Sudoku may send notifications.")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                Button(action: onContinue) {
                    Text("Continue").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.glassProminent)
                Button(action: onCancel) {
                    Text("Not now").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glass)
            }
        }
        .padding(24)
    }
}

/// The progress file to share, named like the web game's ("sudoku-progress-<day>.json").
private struct ProgressFile: Transferable {
    var data: Data
    var name = "sudoku-progress-\(DateKey.today).json"

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let url = URL.temporaryDirectory.appending(path: file.name)
            try file.data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
