// GameCenterGoals.swift
// The Game Center leaderboards and achievements, worked out from the records so the app only has
// to send them (App/Sources/GameCenter.swift). The IDs are the ones set up in App Store Connect.
// Relaxed games (Show mistakes or Mistake limit off at some point, Game.relaxed) count for neither
// the best-time leaderboards nor the skill achievements (a level won, perfect, no hints, streaks):
// those come from the ranked stats. Wins in total and the dailies count every game.

import SudokuEngine

public enum GameCenterGoals {
    static let prefix = "com.egenesio.sudoku."

    // MARK: Leaderboards

    /// A level's best time in seconds (Elapsed Time - To the Second, low to high), games that
    /// weren't relaxed only.
    public static func bestTimeLeaderboard(_ level: Level) -> String { prefix + "best." + level.rawValue }
    /// The most dailies solved on consecutive days (Integer, high to low).
    public static let dailyStreakLeaderboard = prefix + "daily.streak"

    /// The score for every leaderboard the records have one for.
    public static func scores(_ r: Records) -> [String: Int] {
        var s: [String: Int] = [:]
        for lv in Level.allCases where r[lv].rankedBestTime > 0 { s[bestTimeLeaderboard(lv)] = r[lv].rankedBestTime }
        let run = DailyCalendar.longestRun(r.daily)
        if run > 0 { s[dailyStreakLeaderboard] = run }
        return s
    }

    // MARK: Achievements

    public static func win(_ level: Level) -> String { prefix + "ach.win." + level.rawValue }
    public static let perfect = prefix + "ach.perfect"
    public static let noHints = prefix + "ach.nohints"
    public static let streak5 = prefix + "ach.streak5"
    public static let streak10 = prefix + "ach.streak10"
    public static let daily1 = prefix + "ach.daily1"
    public static let daily7 = prefix + "ach.daily7"
    public static let daily30 = prefix + "ach.daily30"
    /// Every daily of a month: the app's trophy. Can be earned more than once.
    public static let month = prefix + "ach.month"
    public static let wins10 = prefix + "ach.wins10"
    public static let wins100 = prefix + "ach.wins100"
    public static let wins500 = prefix + "ach.wins500"

    /// Every achievement, in the order Game Center lists them.
    public static let achievements: [String] = Level.allCases.map(win) + [
        perfect, noHints, streak5, streak10, daily1, daily7, daily30, month, wins10, wins100, wins500,
    ]

    /// How far along each achievement is, in percent (0-100), from the records. Those not started
    /// are left out. Winning without hints isn't in the records: see `earned(by:)`.
    public static func progress(_ r: Records) -> [String: Double] {
        var p: [String: Double] = [:]
        func set(_ id: String, _ done: Int, of goal: Int) {
            guard done > 0 else { return }
            p[id] = min(100, Double(done) * 100 / Double(goal))
        }
        let stats = Level.allCases.map { r[$0] }
        // every ranked win sets a ranked best time
        for lv in Level.allCases { set(win(lv), r[lv].rankedBestTime > 0 ? 1 : 0, of: 1) }
        set(perfect, stats.map(\.rankedPerfect).reduce(0, +), of: 1)
        let bestStreak = stats.map(\.rankedBestStreak).max() ?? 0
        set(streak5, bestStreak, of: 5)
        set(streak10, bestStreak, of: 10)
        let run = DailyCalendar.longestRun(r.daily)
        set(daily1, r.daily.count, of: 1)
        set(daily7, run, of: 7)
        set(daily30, run, of: 30)
        set(month, DailyCalendar.completedMonths(r.daily).count, of: 1)
        let won = stats.map(\.won).reduce(0, +)
        set(wins10, won, of: 10)
        set(wins100, won, of: 100)
        set(wins500, won, of: 500)
        return p
    }

    /// Achievements a game just won earns that the records can't show later. A relaxed game earns
    /// none.
    public static func earned(by g: Game) -> [String] {
        g.won && !g.relaxed && g.hints == GameRules.hintsPerGame && g.adHints == 0 ? [noHints] : []
    }
}
