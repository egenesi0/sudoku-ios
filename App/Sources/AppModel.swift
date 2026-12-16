import Foundation
import Observation
import SudokuEngine
import SudokuGame

/// Everything the app remembers: settings, stats and history, dailies, and the one game in
/// progress. Saved as JSON strings under the web game's `sudoku:*` keys, so the same export file
/// works on the web, Android and iOS (M4 adds the 1.x migration and iCloud sync).
@MainActor
@Observable
final class AppModel {
    private let defaults: UserDefaults

    var settings: GameSettings { didSet { save("settings", settings); applyFeedback() } }
    var records: Records
    /// The game in progress (classic or daily), as in the web game's single `sudoku:game` slot.
    private(set) var game: Game?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        settings = Self.load(defaults, "settings") ?? GameSettings()
        let stats: [String: LevelStats] = Self.load(defaults, "stats") ?? [:]
        let history: [HistoryEntry] = Self.load(defaults, "history") ?? []
        let daily: [String: DailyResult] = Self.load(defaults, "daily") ?? [:]
        records = Records(stats: stats, history: history, daily: daily)
        game = Self.load(defaults, "game")
        applyFeedback()
    }

    private func applyFeedback() {
        Feedback.shared.soundOn = settings.sound
        Feedback.shared.hapticsOn = settings.haptics
    }

    // MARK: Games

    var today: String { DateKey.today }

    /// The game to continue on Home, if any.
    var resumable: Game? { game.flatMap { $0.isOver ? nil : $0 } }

    var todaysDaily: DailyResult? { records.daily[today] }

    /// Starting this would throw away a game in progress.
    func wouldReplace(daily: Bool = false) -> Bool {
        guard let g = game, g.isInProgress, !g.lost else { return false }
        return !(daily && g.mode == .daily && g.date == today)
    }

    /// Starts a classic game. A game in progress counts as quit (its streak ends).
    func startClassic(_ level: Level, seed: UInt32? = nil) {
        finishCurrent()
        let g = seed.map { Game.new(level, seed: $0) } ?? Game.new(level)
        records.started(level)
        saveRecords()
        update(g)
    }

    /// Continues today's daily, or starts it.
    func startDaily(_ date: String? = nil) {
        let key = date ?? today
        if let g = game, g.mode == .daily, g.date == key, !g.won { return }
        guard let g = Game.daily(key) else { return }
        finishCurrent()
        records.started(g.level)
        saveRecords()
        update(g)
    }

    /// The same puzzle starts again after a loss.
    func noteStarted(_ level: Level) {
        records.started(level)
        saveRecords()
    }

    /// Books the current game as quit or lost before it is replaced.
    private func finishCurrent() {
        guard let g = game else { return }
        if g.lost { records.ended(g, .lost, today: today) }
        else if g.isInProgress { records.ended(g, .quit, today: today) }
        saveRecords()
    }

    func update(_ g: Game?) {
        game = g
        save("game", g)
    }

    /// The game was won: book it and clear the slot.
    func booked(win g: Game, bonus: WinBonus) -> WinSummary {
        let summary = records.won(g, bonus: bonus, today: today)
        saveRecords()
        update(nil)
        return summary
    }

    /// The lost game was let go (Home, New game): book it and clear the slot.
    func bookLoss() {
        guard let g = game, g.lost else { return }
        records.ended(g, .lost, today: today)
        saveRecords()
        update(nil)
    }

    // MARK: Storage

    private func saveRecords() {
        save("stats", records.statsByName)
        save("history", records.history)
        save("daily", records.daily)
    }

    private static func load<T: Decodable>(_ d: UserDefaults, _ name: String) -> T? {
        guard let s = d.string(forKey: "sudoku:" + name), let data = s.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func save<T: Encodable>(_ name: String, _ value: T?) {
        let key = "sudoku:" + name
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(String(decoding: data, as: UTF8.self), forKey: key)
    }
}
