import SwiftUI
import SudokuEngine

enum AppTab: String, Hashable {
    case play, daily, me
}

struct RootView: View {
    @State private var tab = Launch.tab
    @State private var game = GameModel(level: Launch.level, seed: Launch.seed)
    @State private var daily = GameModel(puzzle: Daily.puzzle(for: DateKey.today) ?? generate(.easy, seed: 0))

    var body: some View {
        TabView(selection: $tab) {
            Tab("Play", systemImage: "square.grid.3x3.fill", value: AppTab.play) {
                NavigationStack {
                    PlayView(title: "Sudoku", game: game) { level in
                        game.start(generate(level, seed: UInt32.random(in: .min ... .max)))
                    }
                }
            }
            Tab("Daily", systemImage: "calendar", value: AppTab.daily) {
                NavigationStack {
                    PlayView(title: "Daily", subtitle: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)), game: daily)
                }
            }
            Tab("Me", systemImage: "person.crop.circle", value: AppTab.me) {
                NavigationStack {
                    MeView()
                }
            }
        }
        .onAppear {
            if Launch.demoMoves > 0 {
                game.playDemo(moves: Launch.demoMoves)
                daily.playDemo(moves: Launch.demoMoves)
            }
        }
    }
}
