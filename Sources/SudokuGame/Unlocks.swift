// Unlocks.swift
// Locked levels, as in the Android app (sudoku-android native/ui.js): Easy and Medium are open,
// each harder level opens after enough wins on the one before it and earns that level's trophy.
// Unlocks are kept in the trophies map ({"hard": "YYYY-MM-DD", ...}, the "sudoku:trophies" key,
// which Android shares with its "month:YYYY-MM" notes), so they survive Reset statistics and
// travel with the progress file and iCloud.

import SudokuEngine

public enum Unlocks {
    public struct Rule: Sendable, Equatable {
        /// The level whose wins open this one.
        public var after: Level
        public var wins: Int
    }

    /// The levels that start locked, in order.
    public static let lockable: [Level] = [.hard, .expert, .master, .extreme]

    public static func rule(_ level: Level) -> Rule? {
        switch level {
        case .easy, .medium: nil
        case .hard: Rule(after: .medium, wins: 2)
        case .expert: Rule(after: .hard, wins: 4)
        case .master: Rule(after: .expert, wins: 10)
        case .extreme: Rule(after: .master, wins: 14)
        }
    }

    public static func isOpen(_ level: Level, _ trophies: [String: String]) -> Bool {
        rule(level) == nil || trophies[level.rawValue] != nil
    }

    /// Wins so far towards a locked level, capped at what it needs.
    public static func progress(_ level: Level, _ records: Records) -> Int {
        guard let r = rule(level) else { return 0 }
        return min(records[r.after].won, r.wins)
    }

    /// Opens every level that is due, in order (one win can't skip a level), noting the day.
    /// Returns the levels opened now.
    @discardableResult
    public static func grant(_ records: inout Records, today: String) -> [Level] {
        var fresh: [Level] = []
        for lv in lockable {
            guard let r = rule(lv), records.trophies[lv.rawValue] == nil,
                  isOpen(r.after, records.trophies), records[r.after].won >= r.wins else { continue }
            records.trophies[lv.rawValue] = today
            fresh.append(lv)
        }
        return fresh
    }
}
