import SwiftUI
import SudokuEngine
import SudokuGame

/// A numbered row of a results list ("01  Points  1,860").
private struct ResultRow<Value: View>: View {
    var number: Int
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @ViewBuilder var value: Value

    var body: some View {
        HStack(spacing: 14) {
            Text(String(format: "%02d", number))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Color.textSecondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle { Text(subtitle).font(.footnote).foregroundStyle(Color.textSecondary) }
            }
            Spacer()
            value.font(.syne(.bold, size: 18, relativeTo: .body))
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 54)
        .accessibilityElement(children: .combine)
    }
}

private struct ResultList<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(Array(rows.enumerated()), id: \.offset) { k, row in
                    if k > 0 { Divider().overlay(Color.line) }
                    row
                }
            }
        }
        .background(Color.card, in: .rect(cornerRadius: 22))
    }
}

private struct BigButton: View {
    var title: LocalizedStringKey
    var prominent = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(prominent ? Color.onAccent : Color.primary)
                .background(prominent ? Color.accentColor : Color.card, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

/// Mockup ios-6-win.
struct WinScreen: View {
    var game: Game
    var summary: WinSummary
    var onHome: () -> Void
    var onNewGame: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.pureBlack) private var pureBlack
    @State private var shareImage: Image?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button("Close", systemImage: "xmark", action: onHome)
                    .labelStyle(.iconOnly)
                Spacer()
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview(Text(shareTitle), image: shareImage)) {
                        Label("Share", systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
                    }
                }
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .frame(minHeight: 44)

            WinSummaryContent(game: game, summary: summary)

            Spacer()
            HStack(spacing: 10) {
                BigButton(title: "Home", action: onHome).frame(width: 118)
                BigButton(title: game.mode == .daily ? "Done" : "New game", prominent: true, action: onNewGame)
            }
        }
        .padding(20)
        .background(.appBackground)
        .task(id: [colorScheme == .dark, pureBlack]) { renderShareImage() }
    }

    private var shareTitle: String {
        String(localized: "I solved a \(game.level.title) Sudoku in \(formatTime(game.time))")
    }

    /// The win page as a picture for the share sheet: the same summary on the app's
    /// background, with the app's name and address underneath, in the current appearance.
    private func renderShareImage() {
        let card = WinShareCard(game: game, summary: summary)
            .environment(\.colorScheme, colorScheme)
            .environment(\.pureBlack, pureBlack)
            .environment(\.dynamicTypeSize, min(dynamicTypeSize, .xxLarge))
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return }
        shareImage = Image(uiImage: image)
    }
}

/// What the win page says: the level, the time and the results.
private struct WinSummaryContent: View {
    var game: Game
    var summary: WinSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if game.mode == .daily { Eyebrow("Solved · Daily · \(game.level.title)") } else { Eyebrow("Solved · \(game.level.title)") }
            }
            .padding(.top, 24)
            Text(game.mistakes == 0 ? "Clean solve. Your time is" : "Solved. Your time is")
                .font(.title3)
                .foregroundStyle(Color.textSecondary)
                .padding(.top, 6)
            HStack(alignment: .center, spacing: 12) {
                Text(formatTime(game.time))
                    .font(.syne(.extraBold, size: 84, relativeTo: .largeTitle))
                    .foregroundStyle(Color.accentColor)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                if summary.record {
                    Label("new best", systemImage: "trophy")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.gold)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.goldSoft, in: .rect(cornerRadius: 10))
                }
            }
            .padding(.vertical, 18)

            ResultList {
                ResultRow(number: 1, title: "Points") { Text(formatNumber(game.score)) }
                ResultRow(number: 2, title: "Mistakes") { Text("\(game.mistakes)") }
                ResultRow(number: 3, title: "Time bonus") { Text("+\(formatNumber(summary.bonus.time))") }
                if summary.previousBest > 0 {
                    ResultRow(number: 4, title: "Previous best") { Text(formatTime(summary.previousBest)) }
                }
                ResultRow(number: summary.previousBest > 0 ? 5 : 4, title: "\(game.level.title) streak",
                          subtitle: summary.streak == 1 ? "First win in a row" : "Wins in a row") {
                    Text("\(summary.streak)")
                }
            }
        }
    }
}

/// The picture shared from the win page.
private struct WinShareCard: View {
    var game: Game
    var summary: WinSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WinSummaryContent(game: game, summary: summary)
            HStack(spacing: 8) {
                Image(systemName: "square.grid.3x3.fill")
                    .foregroundStyle(Color.accentColor)
                Text(verbatim: "Sudoku")
                    .font(.syne(.bold, size: 17, relativeTo: .body))
                Spacer()
                Text(verbatim: "sudoku.egenesio.com")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(.top, 22)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 24)
        .frame(width: 390)
        .background(.appBackground)
    }
}

/// Mockup ios-10-game-over. With a rewarded video loaded and the game's one way back unused, it
/// also offers to watch a video and carry on (`onWatchVideo`, nil hides it).
struct GameOverScreen: View {
    var game: Game
    /// The streak that this loss ends.
    var streak: Int
    var best: Int
    var onTryAgain: () -> Void
    var onHome: () -> Void
    var onNewGame: () -> Void
    var onWatchVideo: (() -> Void)? = nil
    /// The video is on screen.
    var watching = false
    /// The last video couldn't be shown.
    var videoFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button("Close", systemImage: "xmark", action: onHome)
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)

            Eyebrow("Out of mistakes · \(game.level.title)", color: .danger)
                .padding(.top, 24)
            Text("Three wrong numbers. You were")
                .font(.title3)
                .foregroundStyle(Color.textSecondary)
                .padding(.top, 6)
            HStack(alignment: .center, spacing: 14) {
                Text("\(game.empty)")
                    .font(.syne(.extraBold, size: 96, relativeTo: .largeTitle))
                    .foregroundStyle(Color.accentColor)
                Text(game.empty == 1 ? "cell\nfrom done" : "cells\nfrom done")
                    .font(.title3)
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(.vertical, 14)

            ResultList {
                ResultRow(number: 1, title: "Time") { Text(formatTime(game.time)) }
                ResultRow(number: 2, title: "Filled") { Text("\(game.filled)/81") }
                ResultRow(number: 3, title: "Mistakes") {
                    Text("\(game.mistakes)/\(GameRules.maxMistakes)").foregroundStyle(Color.danger)
                }
                ResultRow(number: 4, title: "\(game.level.title) streak", subtitle: "Best \(best)") {
                    HStack(spacing: 6) {
                        Text("\(streak)").foregroundStyle(Color.textSecondary)
                        Image(systemName: "arrow.right").font(.footnote).foregroundStyle(Color.textSecondary)
                        Text("0")
                    }
                }
            }

            VStack(spacing: 6) {
                Text("Try again restarts this puzzle with no mistakes. It counts as a loss in your stats either way.")
                if videoFailed {
                    Text("No video right now. Try again in a moment.")
                }
            }
            .font(.footnote)
            .foregroundStyle(Color.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)

            Spacer()
            VStack(spacing: 10) {
                BigButton(title: "Try again", prominent: true, action: onTryAgain)
                if let onWatchVideo {
                    BigButton(title: "Watch a video to continue", action: onWatchVideo)
                        .disabled(watching)
                        .opacity(watching ? 0.5 : 1)
                }
                HStack(spacing: 10) {
                    BigButton(title: "Home", action: onHome)
                    BigButton(title: game.mode == .daily ? "Back to Daily" : "New \(game.level.title) game", action: onNewGame)
                }
            }
        }
        .padding(20)
        .background(.appBackground)
    }
}
