// Daily.swift
// The daily challenge, as sudoku-game's js/game.js picks it: one puzzle per calendar day,
// the same for everyone, seeded with hashSeed("daily:YYYY-MM-DD").

public enum Daily {
    /// Level of each daily puzzle by weekday, 0 = Sunday (game.js DAILY_LEVELS).
    public static let levels: [Level] = [.master, .easy, .medium, .hard, .medium, .hard, .expert]

    /// First day of the daily calendar (game.js DAILY_START).
    public static let start = "2025-01-01"

    /// Seed for a date key "YYYY-MM-DD".
    public static func seed(for dateKey: String) -> UInt32 { hashSeed("daily:\(dateKey)") }

    /// Level for a date key "YYYY-MM-DD".
    public static func level(for dateKey: String) -> Level? {
        guard let wd = weekday(dateKey) else { return nil }
        return levels[wd]
    }

    /// The daily puzzle for a date key "YYYY-MM-DD".
    public static func puzzle(for dateKey: String) -> Puzzle? {
        guard let level = level(for: dateKey) else { return nil }
        return generate(level, seed: seed(for: dateKey))
    }

    /// Day of the week (0 = Sunday) of a Gregorian date key, with no time zone involved.
    public static func weekday(_ dateKey: String) -> Int? {
        let parts = dateKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        // Sakamoto's method
        let t = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
        let m = parts[1], d = parts[2]
        let y = m < 3 ? parts[0] - 1 : parts[0]
        return (y + y / 4 - y / 100 + y / 400 + t[m - 1] + d) % 7
    }
}
