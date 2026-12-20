import SwiftUI
import SudokuEngine
import SudokuGame

/// The hint sheet (mockup ios-3-hint): which hint of three, the technique, the cell, the
/// explanation, and Show cell / Place n. The board keeps the gold explanation behind it.
/// With the free hints used up it offers a short video for one more, when one is loaded.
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
        .sheetBackground()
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
        } else if offersVideo {
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Text("Not now").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                Button { session.watchVideoForHint() } label: {
                    Label("Watch video", systemImage: "play.rectangle").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .disabled(session.watching)
            }
            .controlSize(.large)
        } else {
            Button { dismiss() } label: { Text("OK").frame(maxWidth: .infinity, minHeight: 34) }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
        }
    }

    private var offersVideo: Bool { session.canOfferVideoHint || session.watching }

    private var eyebrow: String {
        guard session.hint != nil else { return String(localized: "No hints left") }
        if session.game.adHints > 0 {
            return String(localized: "Extra hint \(session.game.adHints) of \(GameRules.adHintsPerGame)")
        }
        let used = GameRules.hintsPerGame - session.hintsLeft
        return String(localized: "Hint \(max(used, 1)) of \(GameRules.hintsPerGame)")
    }

    private var title: String {
        guard let h = session.hint else {
            // the free three are gone; once the videos' three are too, that's all
            return session.game.adHints > 0 && !session.game.canEarnAdHint
                ? String(localized: "That's all for this game") : String(localized: "That's all three")
        }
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
        guard let h = session.hint else {
            if session.videoFailed { return String(localized: "No video right now. Try again in a moment.") }
            if offersVideo { return String(localized: "Watch a short video for one more hint? (\(session.game.adHintsLeft) left for this game)") }
            return String(localized: "No hints left for this game.")
        }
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
