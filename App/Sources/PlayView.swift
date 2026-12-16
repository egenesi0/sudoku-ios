import SwiftUI
import SudokuEngine

extension Level {
    var title: String { rawValue.capitalized }
}

/// The play screen: status row, board, number pad. Daily uses it without the New game menu.
struct PlayView: View {
    var title: String
    var subtitle: String?
    var game: GameModel
    var onNewGame: ((Level) -> Void)?
    @State private var pendingLevel: Level?

    var body: some View {
        VStack(spacing: 20) {
            StatusRow(game: game, onNewGame: onNewGame)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            BoardView(game: game)
            // Nine buttons in a row can't grow past this and still show their digits.
            NumberPad(game: game)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .frame(maxHeight: .infinity, alignment: .top)
        .navigationTitle(title)
        .navigationSubtitle(subtitle ?? "")
        .toolbar {
            if let onNewGame {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(Level.allCases, id: \.self) { level in
                            Button(level.title) {
                                if game.isInProgress { pendingLevel = level } else { onNewGame(level) }
                            }
                        }
                    } label: {
                        Label("New game", systemImage: "plus")
                    }
                }
            }
        }
        .confirmationDialog(
            "Start a new \(pendingLevel?.title ?? "") game?",
            isPresented: Binding(get: { pendingLevel != nil }, set: { if !$0 { pendingLevel = nil } }),
            titleVisibility: .visible,
            presenting: pendingLevel
        ) { level in
            Button("New game", role: .destructive) { onNewGame?(level) }
        } message: { _ in
            Text("Your current game will be lost.")
        }
        .sensoryFeedback(.success, trigger: game.isSolved) { _, solved in solved }
        .sensoryFeedback(.error, trigger: game.mistakes)
    }
}

private struct StatusRow: View {
    var game: GameModel
    var onNewGame: ((Level) -> Void)?

    var body: some View {
        HStack {
            Text(game.level.title)
                .font(.headline)
            Spacer()
            if game.isSolved {
                Label("Solved", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.tint)
            } else if game.isLost {
                Label("Game over", systemImage: "xmark.octagon.fill")
                    .foregroundStyle(.red)
                if let onNewGame {
                    Button("Try again") { onNewGame(game.level) }
                        .buttonStyle(.glassProminent)
                        .controlSize(.small)
                }
            } else {
                Label("\(game.mistakes)/\(GameModel.maxMistakes)", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(game.mistakes > 0 ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                    .accessibilityLabel("Mistakes \(game.mistakes) of \(GameModel.maxMistakes)")
            }
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect()
    }
}

private struct NumberPad: View {
    var game: GameModel

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                ForEach(1...9, id: \.self) { d in
                    let left = game.remaining(d)
                    Button {
                        game.place(d)
                    } label: {
                        Text("\(d)")
                            .font(.title2.weight(.semibold).monospacedDigit())
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .disabled(left == 0 || game.isOver)
                    .accessibilityLabel("\(d), \(left) left")
                }
            }
            Button {
                game.erase()
            } label: {
                Label("Erase", systemImage: "delete.left")
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.glass)
            .disabled(game.isOver)
        }
    }
}
