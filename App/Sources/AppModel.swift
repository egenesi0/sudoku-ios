import Foundation
import Observation
import SudokuEngine
import SudokuGame

/// Everything the app remembers: settings, stats and history, dailies, and the one game in
/// progress. Saved as JSON strings under the web game's `sudoku:*` keys, so the same export file
/// works on the web, Android and iOS. 1.x data is brought over once (Migration), and everything
/// is kept in step with the player's other devices through iCloud (CloudSync.swift).
@MainActor
@Observable
final class AppModel {
    let defaults: UserDefaults

    var settings: GameSettings {
        didSet {
            save("settings", settings)
            applyFeedback()
            noteSettingsInGame()
        }
    }
    var records: Records
    /// The game in progress (classic or daily), as in the web game's single `sudoku:game` slot.
    private(set) var game: Game?
    /// Levels unlocked by the last win, still to be announced (RootView shows them one by one).
    var unlocked: [Level] = []
    /// The play screen's session, which keeps its own copy of the game while it's open.
    @ObservationIgnored weak var playing: PlaySession?

    /// iCloud key-value store while sync is on (CloudSync.swift).
    @ObservationIgnored var cloud: NSUbiquitousKeyValueStore?
    @ObservationIgnored var cloudObserver: (any NSObjectProtocol)?
    /// Set while values from iCloud are being applied, so they aren't stamped and sent back.
    @ObservationIgnored var applyingCloud = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if defaults == .standard { Migration.run(defaults) }
        settings = Self.load(defaults, "settings") ?? GameSettings()
        let stats: [String: LevelStats] = Self.load(defaults, "stats") ?? [:]
        let history: [HistoryEntry] = Self.load(defaults, "history") ?? []
        let daily: [String: DailyResult] = Self.load(defaults, "daily") ?? [:]
        records = Records(stats: stats, history: history, daily: daily,
                          resetAt: defaults.double(forKey: Self.resetKey),
                          trophies: Self.load(defaults, "trophies") ?? [:])
        game = Self.load(defaults, "game")
        // a game saved while Show mistakes or Mistake limit was off is relaxed (game.js does the
        // same); it's saved with the next move, so its iCloud stamp stays as it was
        if var g = game, g.note(settings) { game = g }
        // levels earned before this version (or on Android, through a progress file) open quietly
        if !Unlocks.grant(&records, today: DateKey.today).isEmpty { save("trophies", records.trophies) }
        stampExisting()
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
    func wouldReplace(daily: Bool = false, date: String? = nil) -> Bool {
        guard let g = game, g.isInProgress, !g.lost else { return false }
        return !(daily && g.mode == .daily && g.date == (date ?? today))
    }

    /// The daily of that day still being played, if any.
    func dailyInProgress(_ date: String) -> Game? {
        game.flatMap { $0.mode == .daily && $0.date == date && !$0.isOver ? $0 : nil }
    }

    /// Starts a classic game. A game in progress counts as quit (its streak ends).
    func startClassic(_ level: Level, seed: UInt32? = nil) {
        finishCurrent()
        let relaxed = settings.isRelaxed
        let g = seed.map { Game.new(level, seed: $0, relaxed: relaxed) } ?? Game.new(level, relaxed: relaxed)
        records.started(level)
        saveRecords()
        update(g)
    }

    /// Continues today's daily, or starts it.
    func startDaily(_ date: String? = nil) {
        let key = date ?? today
        if let g = game, g.mode == .daily, g.date == key, !g.isOver { return }
        guard let g = Game.daily(key, relaxed: settings.isRelaxed) else { return }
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

    /// Show mistakes or Mistake limit was just turned off: the game in progress becomes relaxed.
    private func noteSettingsInGame() {
        if let session = playing, session.owns(game) {
            session.noteSettings()
        } else if var g = game, !g.isOver, g.note(settings) {
            update(g)
        }
    }

    func update(_ g: Game?) {
        game = g
        save("game", g)
        WidgetShare.publish(self)
    }

    /// The game was won: book it and clear the slot.
    func booked(win g: Game, bonus: WinBonus) -> WinSummary {
        let summary = records.won(g, bonus: bonus, today: today)
        unlocked += Unlocks.grant(&records, today: today)
        saveRecords()
        GameCenter.shared.report(win: g, records: records)
        if g.mode == .daily { rescheduleReminders() }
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

    /// Schedules the daily reminders again, skipping the days already solved.
    func rescheduleReminders() {
        let solved = Set(records.daily.keys)
        Task { await Reminders.reschedule(solved: solved) }
    }

    /// Made-up stats, history and dailies for the screenshots (Launch).
    func demoRecords(level: Level) {
        var s = LevelStats()
        s.started = 23; s.won = 18; s.perfect = 6
        s.bestTime = 11 * 60 + 4; s.bestDate = DateKey.string(for: Calendar.current.date(byAdding: .day, value: -20, to: .now)!)
        s.totalTime = 18 * (14 * 60 + 37); s.streak = 4; s.bestStreak = 7; s.bestScore = 1860
        records[level] = s
        let times = [820, 690, 1010, 760, 905, 0, 730, 1090, 650, 840]
        records.history = times.enumerated().map { k, t in
            HistoryEntry(d: DateKey.string(for: Calendar.current.date(byAdding: .day, value: k - 10, to: .now)!),
                         lv: level, t: t == 0 ? 400 : t, s: 1200, m: t == 0 ? 3 : 0, r: t == 0 ? .lost : .won, daily: nil)
        }
        let cal = Calendar.gregorian
        let day = cal.component(.day, from: .now)
        for k in 1..<day where k % 4 != 0 {
            let d = cal.date(byAdding: .day, value: -k, to: .now)!
            let key = DateKey.string(for: d)
            records.daily[key] = DailyResult(time: 600 + k * 7, score: 1500, level: Daily.level(for: key) ?? .easy)
        }
        // last month all solved, for a trophy
        if let lastMonth = cal.date(byAdding: .month, value: -1, to: .now),
           let first = cal.date(from: cal.dateComponents([.year, .month], from: lastMonth)),
           let n = cal.range(of: .day, in: .month, for: first)?.count {
            for k in 0..<n {
                let key = DateKey.string(for: cal.date(byAdding: .day, value: k, to: first)!)
                records.daily[key] = DailyResult(time: 700, score: 1400, level: Daily.level(for: key) ?? .easy)
            }
        }
    }

    // MARK: Storage

    func saveRecords() {
        save("stats", records.statsByName)
        save("history", records.history)
        save("daily", records.daily)
        save("trophies", records.trophies)
        defaults.set(records.resetAt, forKey: Self.resetKey)
        if !applyingCloud { pushRecords() }
        WidgetShare.publish(self)
    }

    /// When the stats were last reset (Records.resetAt). Not a sudoku:* key: the web game has no reset time.
    static let resetKey = "stats.reset"

    // MARK: Locked levels

    /// The level can be started (screenshots open them all).
    func isOpen(_ level: Level) -> Bool {
        Launch.isScreenshot || Unlocks.isOpen(level, records.trophies)
    }

    // MARK: Your data

    /// Reset statistics (Statistics page): stats and history go, here and on the other devices.
    func resetStats() {
        records.resetStats()
        saveRecords()
    }

    /// The progress file of Settings > Your data, the same as the web and Android game's Export.
    func progressFile() -> Data {
        var values: [String: String] = [:]
        for name in ["settings", "stats", "history", "daily", "trophies", "game"] {
            if let s = defaults.string(forKey: "sudoku:" + name) { values["sudoku:" + name] = s }
        }
        return Backup.file(values)
    }

    /// Brings in a progress file (from here, the web or Android). Unlike the web game's Import it
    /// adds to what is here instead of replacing it: the file's games, stats and dailies are merged
    /// in with the iCloud rules, its settings are taken, and its unfinished game only if none is
    /// in progress here. False if the file isn't a progress file.
    func importProgress(_ file: Data) -> Bool {
        guard let values = Backup.values(in: file) else { return false }
        func value<T: Decodable>(_ name: String) -> T? { values["sudoku:" + name].flatMap(Self.decode) }
        if let s: GameSettings = value("settings") { settings = s }
        if var g: Game = value("game"), !g.isOver, resumable == nil {
            g.note(settings)
            update(g)
        }
        // the file counts as played after any reset here, so its games aren't dropped
        let theirs = Records(stats: value("stats") ?? [:], history: value("history") ?? [],
                             daily: value("daily") ?? [:], resetAt: records.resetAt, trophies: value("trophies") ?? [:])
        records = records.merged(with: theirs)
        Unlocks.grant(&records, today: today)
        saveRecords()
        rescheduleReminders()
        return true
    }

    static func load<T: Decodable>(_ d: UserDefaults, _ name: String) -> T? {
        guard let s = d.string(forKey: "sudoku:" + name), let data = s.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    func save<T: Encodable>(_ name: String, _ value: T?) {
        let key = "sudoku:" + name
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(String(decoding: data, as: UTF8.self), forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
        if Self.stampedNames.contains(name) && !applyingCloud {
            setStamp(name, Records.now())
            pushStamped(name)
        }
    }
}
