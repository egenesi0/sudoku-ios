import SwiftUI
import SudokuEngine
import SudokuGame

/// The Me tab. M2 has plain game settings and per-level numbers; M3 brings the designed
/// Stats, Trophies and Settings screens.
struct MeView: View {
    @Bindable var app: AppModel

    private var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }

    var body: some View {
        List {
            Section("Game") {
                Toggle("Show mistakes", isOn: $app.settings.autoCheck)
                Toggle("Mistake limit", isOn: $app.settings.mistakeLimit)
                    .disabled(!app.settings.autoCheck)
                Toggle("Highlight row, column and box", isOn: $app.settings.highlightArea)
                Toggle("Highlight same numbers", isOn: $app.settings.highlightSame)
                Toggle("Highlight clashes", isOn: $app.settings.highlightDup)
                Toggle("Auto-remove notes", isOn: $app.settings.autoNotes)
                Toggle("Timer", isOn: $app.settings.timer)
            }
            Section("Feel") {
                Toggle("Sound effects", isOn: $app.settings.sound)
                Toggle("Haptics", isOn: $app.settings.haptics)
            }
            Section("Levels") {
                ForEach(Level.allCases, id: \.self) { lv in
                    let s = app.records[lv]
                    LabeledContent(lv.title) {
                        Text(s.won == 0 ? "Not won yet" : "\(s.won) won · best \(formatTime(s.bestTime))")
                    }
                }
            }
            Section("About") {
                LabeledContent("Version", value: version)
                Link(destination: URL(string: "https://sudoku.egenesio.com")!) {
                    Label("Play on the web", systemImage: "safari")
                }
            }
        }
        .tint(.accentColor)
        .scrollContentBackground(.hidden)
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle("Me")
    }
}
