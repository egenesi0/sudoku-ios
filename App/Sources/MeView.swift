import SwiftUI

/// Placeholder for the Me tab (trophies, statistics and settings arrive in M3).
struct MeView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }

    var body: some View {
        List {
            Section {
                Label("Statistics", systemImage: "chart.bar.xaxis")
                Label("Trophies", systemImage: "trophy")
                Label("Settings", systemImage: "gearshape")
            } footer: {
                Text("Coming soon: this is an early build of the native app.")
            }
            Section("About") {
                LabeledContent("Version", value: version)
                Link(destination: URL(string: "https://sudoku.egenesio.com")!) {
                    Label("Play on the web", systemImage: "safari")
                }
            }
        }
        .navigationTitle("Me")
    }
}
