import SwiftUI
import SudokuEngine
import SudokuGame

/// The hint sheet (mockup ios-3-hint): which hint of three, the technique, the cell, the
/// explanation, and Show cell / Place n. The board keeps the gold explanation behind it.
struct HintSheet: View {
    var session: PlaySession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Eyebrow(eyebrow, color: .gold)
                Spacer()
                if let h = session.hint, h.cell >= 0, h.kind != .wrong {
                    Button("Replay", systemImage: "arrow.counterclockwise") { session.replayHint() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                }
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
            }
            Text(title)
                .font(.syne(.extraBold, size: 26, relativeTo: .title2))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let h = session.hint, h.cell >= 0 {
                Text("Row \(rowOf[h.cell] + 1) · Column \(colOf[h.cell] + 1)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.textSecondary)
            }
            Text(text)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            buttons
        }
        .padding(20)
        .presentationCornerRadius(32)
    }

    @ViewBuilder private var buttons: some View {
        if let h = session.hint {
            HStack(spacing: 10) {
                if h.cell >= 0 {
                    Button { session.showHintCell() } label: {
                        Text("Show cell").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                }
                if h.kind != .notes || h.fill {
                    Button { session.applyHint() } label: {
                        Text(h.kind == .notes ? "Fill in notes" : "Place \(h.digit)").frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glassProminent)
                }
            }
            .controlSize(.large)
        } else {
            Button { dismiss() } label: { Text("OK").frame(maxWidth: .infinity, minHeight: 34) }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
        }
    }

    private var eyebrow: String {
        guard session.hint != nil else { return String(localized: "No hints left") }
        let used = GameRules.hintsPerGame - session.hintsLeft
        return String(localized: "Hint \(max(used, 1)) of \(GameRules.hintsPerGame)")
    }

    private var title: String {
        guard let h = session.hint else { return String(localized: "That's all three") }
        switch h.kind {
        case .wrong: return String(localized: "Wrong number")
        case .naked: return String(localized: "Naked single")
        case .hiddenRow, .hiddenCol, .hiddenBox: return String(localized: "Hidden single")
        case .advanced: return String(localized: "Advanced step")
        case .notes: return String(localized: "No logical step")
        }
    }

    /// The web game's hint texts (lang/en.json hint-*).
    private var text: String {
        guard let h = session.hint else { return String(localized: "No hints left for this game.") }
        let n = h.digit
        let legend = " " + String(localized: "Gold numbers are the reason. Struck-through notes are ruled out.")
        switch h.kind {
        case .wrong: return String(localized: "That number was wrong: the \(n) goes here.")
        case .naked: return String(localized: "Only \(n) fits in this cell: every other number is already in its row, column or box.") + legend
        case .hiddenRow: return String(localized: "\(n) can only go in this cell within its row.") + legend
        case .hiddenCol: return String(localized: "\(n) can only go in this cell within its column.") + legend
        case .hiddenBox: return String(localized: "\(n) can only go in this cell within its 3×3 box.") + legend
        case .advanced: return String(localized: "A tricky one: once pairs and pointing numbers rule out other cells, only \(n) fits here.") + legend
        case .notes:
            return h.fill
                ? String(localized: "No logical step from here. Fill in notes to see the numbers every empty cell could still take.")
                : String(localized: "No logical step from here, and the empty cells already show every possible number.")
        }
    }
}
