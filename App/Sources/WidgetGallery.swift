import SudokuEngine
import SudokuGame
import SwiftUI
import WidgetKit

/// The widgets drawn in the app, in their states, for the CI screenshots (-screen widgets):
/// widgets themselves can't be shot in the Simulator. Sizes of a 6.3" iPhone.
struct WidgetGallery: View {
    @Environment(\.pureBlack) private var pureBlack

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("New game").font(.headline)
                HStack(spacing: 14) {
                    tile(NewGameView(entry: newGame(.random), size: .systemSmall))
                    tile(NewGameView(entry: newGame(.hard, playing: true), size: .systemSmall))
                }
                tile(NewGameView(entry: newGame(.random), size: .systemMedium), medium: true)
                Text("Daily").font(.headline)
                HStack(spacing: 14) {
                    tile(DailyWidgetView(entry: daily(.playing), size: .systemSmall))
                    tile(DailyWidgetView(entry: daily(.solved), size: .systemSmall))
                }
                tile(DailyWidgetView(entry: daily(.fresh), size: .systemMedium), medium: true)
                Text("Lock Screen").font(.headline)
                HStack(spacing: 14) {
                    lock(.fresh, .grid); lock(.playing, .grid); lock(.solved, .grid); lock(.solved, .streak)
                }
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(LinearGradient(colors: [.indigo, .purple.opacity(0.7)], startPoint: .top, endPoint: .bottom),
                            in: .rect(cornerRadius: 24))
                .environment(\.colorScheme, .dark)
            }
            .padding(20)
        }
        .background(.appBackground)
    }

    private func tile(_ v: some View, medium: Bool = false) -> some View {
        v.padding(15)
            .frame(width: medium ? 364 : 170, height: 170)
            .background(WidgetCard(pureBlack: pureBlack))
            .clipShape(.rect(cornerRadius: 22))
            .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
    }

    private func lock(_ state: DayState, _ shows: LockShows) -> some View {
        DailyLockView(entry: DailyLockEntry(date: .now, base: daily(state), shows: shows))
            .foregroundStyle(.white)
            .frame(width: 72, height: 72)
            .background(.white.opacity(0.18), in: .circle)
    }

    private enum DayState { case fresh, playing, solved }

    private func game(_ g: Game, fill n: Int) -> Game {
        var g = g
        var k = 0
        for i in 0..<81 where g.values[i] == 0 && k < n {
            g.values[i] = g.solution[i]
            k += 1
        }
        g.time = 7 * 60 + 48
        return g
    }

    private func records(streak: Int, today: Bool) -> Records {
        var r = Records()
        let cal = Calendar.gregorian
        for k in (today ? 0 : 1)..<(streak + (today ? 0 : 1)) {
            if let d = cal.date(byAdding: .day, value: -k, to: .now) {
                r.daily[DateKey.string(for: d)] = DailyResult(time: 581, score: 1860, level: .hard)
            }
        }
        r.trophies = ["hard": "2026-12-01", "expert": "2026-12-10"]
        return r
    }

    private func entry(_ g: Game?, _ r: Records) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: WidgetSnapshot(game: g, records: r, since: "2000-01-01"), pureBlack: pureBlack)
    }

    private func newGame(_ choice: LevelChoice, playing: Bool = false) -> NewGameEntry {
        let g = playing ? game(Game.new(.hard, seed: 3), fill: 20) : nil
        return NewGameEntry(date: .now, base: entry(g, records(streak: 4, today: false)), choice: choice)
    }

    private func daily(_ s: DayState) -> SnapshotEntry {
        switch s {
        case .fresh: entry(nil, records(streak: 2, today: false))
        case .playing: entry(Game.daily(DateKey.today).map { game($0, fill: 30) }, records(streak: 4, today: false))
        case .solved: entry(nil, records(streak: 5, today: true))
        }
    }
}
