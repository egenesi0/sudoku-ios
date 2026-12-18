// Records.swift
// Stats per level, the last 50 finished games and the dailies solved. Same JSON shapes as the
// web game's `sudoku:stats`, `sudoku:history` and `sudoku:daily` keys (store.js emptyStats,
// game.js recordGame, win).

import SudokuEngine

public struct LevelStats: Codable, Equatable, Sendable {
    public var started = 0
    public var won = 0
    public var perfect = 0
    /// Seconds, 0 = none yet.
    public var bestTime = 0
    /// YYYY-MM-DD of the best time.
    public var bestDate = ""
    public var totalTime = 0
    public var streak = 0
    public var bestStreak = 0
    public var bestScore = 0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        started = try c.decodeIfPresent(Int.self, forKey: .started) ?? 0
        won = try c.decodeIfPresent(Int.self, forKey: .won) ?? 0
        perfect = try c.decodeIfPresent(Int.self, forKey: .perfect) ?? 0
        bestTime = try c.decodeIfPresent(Int.self, forKey: .bestTime) ?? 0
        bestDate = try c.decodeIfPresent(String.self, forKey: .bestDate) ?? ""
        totalTime = try c.decodeIfPresent(Int.self, forKey: .totalTime) ?? 0
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        bestStreak = try c.decodeIfPresent(Int.self, forKey: .bestStreak) ?? 0
        bestScore = try c.decodeIfPresent(Int.self, forKey: .bestScore) ?? 0
    }
}

public enum GameResult: String, Codable, Sendable {
    case won, lost, quit
}

/// One finished game: { d, lv, t, s, m, r, daily? }.
public struct HistoryEntry: Codable, Equatable, Sendable {
    public var d: String
    public var lv: Level
    public var t: Int
    public var s: Int
    public var m: Int
    public var r: GameResult
    public var daily: Bool?

    public init(d: String, lv: Level, t: Int, s: Int, m: Int, r: GameResult, daily: Bool? = nil) {
        self.d = d; self.lv = lv; self.t = t; self.s = s; self.m = m; self.r = r; self.daily = daily
    }
}

/// A solved daily: { time, score, level }.
public struct DailyResult: Codable, Equatable, Sendable {
    public var time: Int
    public var score: Int
    public var level: Level

    public init(time: Int, score: Int, level: Level) {
        self.time = time; self.score = score; self.level = level
    }
}

/// What a win changed, for the win screen.
public struct WinSummary: Equatable, Sendable {
    public var bonus: WinBonus
    /// A new best time (not on the first win of the level).
    public var record: Bool
    /// The best time before this game, 0 if none.
    public var previousBest: Int
    public var streak: Int
}

public struct Records: Equatable, Sendable {
    public static let historyLimit = 50

    public var stats: [Level: LevelStats]
    public var history: [HistoryEntry]
    public var daily: [String: DailyResult]

    public init(stats: [String: LevelStats] = [:], history: [HistoryEntry] = [], daily: [String: DailyResult] = [:]) {
        var s: [Level: LevelStats] = [:]
        for lv in Level.allCases { s[lv] = stats[lv.rawValue] ?? LevelStats() }
        self.stats = s
        self.history = history
        self.daily = daily
    }

    /// Stats keyed by level name, for saving.
    public var statsByName: [String: LevelStats] {
        Dictionary(uniqueKeysWithValues: stats.map { ($0.key.rawValue, $0.value) })
    }

    public subscript(level: Level) -> LevelStats {
        get { stats[level] ?? LevelStats() }
        set { stats[level] = newValue }
    }

    public mutating func started(_ level: Level) { self[level].started += 1 }

    public mutating func record(_ g: Game, _ result: GameResult, today: String) {
        history.append(HistoryEntry(d: today, lv: g.level, t: g.time, s: g.score, m: g.mistakes, r: result,
                                    daily: g.mode == .daily ? true : nil))
        if history.count > Self.historyLimit { history.removeFirst(history.count - Self.historyLimit) }
    }

    /// A game ended unfinished (lost, or given up for another one): the level's streak ends.
    public mutating func ended(_ g: Game, _ result: GameResult, today: String) {
        self[g.level].streak = 0
        record(g, result, today: today)
    }

    /// Books a won game; `g` must already have had `finishWin`.
    public mutating func won(_ g: Game, bonus: WinBonus, today: String) -> WinSummary {
        var s = self[g.level]
        let previous = s.bestTime
        let isRecord = s.bestTime == 0 || g.time < s.bestTime
        s.won += 1
        if g.mistakes == 0 { s.perfect += 1 }
        if isRecord {
            s.bestTime = g.time
            s.bestDate = today
        }
        s.totalTime += g.time
        s.streak += 1
        s.bestStreak = max(s.bestStreak, s.streak)
        s.bestScore = max(s.bestScore, g.score)
        self[g.level] = s
        record(g, .won, today: today)
        if g.mode == .daily, let date = g.date {
            daily[date] = DailyResult(time: g.time, score: g.score, level: g.level)
        }
        return WinSummary(bonus: bonus, record: isRecord && s.won > 1, previousBest: previous, streak: s.streak)
    }
}
