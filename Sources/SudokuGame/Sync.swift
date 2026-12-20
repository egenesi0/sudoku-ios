// Sync.swift
// How two copies of the saved data (this device and iCloud) become one. Pure functions, so the
// rules are tested on Linux; the app does the reading and writing (CloudSync.swift).
//
// - Settings, appearance and the game in progress: the newest copy wins (Stamped).
// - Stats per level: counters and bests never go down (max), the best time is the lowest, and the
//   current streak comes from the copy that changed last. The ranked stats (games that weren't
//   relaxed) follow the same rules.
// - History: union of both lists, oldest first, the last 50 kept.
// - Dailies: union by date; if both solved the same day, the higher score stays.
// - Trophies (unlocked levels): union; the earlier day stays. A reset doesn't touch them.
// - Reset statistics: the newest reset wins. A copy from before it loses its stats and the
//   games it played before the reset, then the rules above apply.

import SudokuEngine

/// A value with the time it last changed (seconds since 1970). `value` nil means "cleared",
/// which still beats an older value: a game finished on one device ends it on the others.
public struct Stamped<Value: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public var m: Double
    public var value: Value?

    public init(_ value: Value?, at m: Double) {
        self.value = value
        self.m = m
    }

    /// The newer of the two; on a tie, self.
    public func newest(_ other: Stamped) -> Stamped { other.m > m ? other : self }
}

extension LevelStats {
    /// Both copies of one level's stats as one.
    public func merged(with o: LevelStats) -> LevelStats {
        var r = LevelStats()
        r.started = max(started, o.started)
        r.won = max(won, o.won)
        r.perfect = max(perfect, o.perfect)
        r.totalTime = max(totalTime, o.totalTime)
        r.bestScore = max(bestScore, o.bestScore)
        r.bestStreak = max(bestStreak, o.bestStreak)
        let newer = (o.m ?? 0) > (m ?? 0) ? o : self
        r.streak = newer.streak
        r.m = max(m ?? 0, o.m ?? 0) > 0 ? max(m ?? 0, o.m ?? 0) : nil
        switch (bestTime, o.bestTime) {
        case (0, _): (r.bestTime, r.bestDate) = (o.bestTime, o.bestDate)
        case (_, 0): (r.bestTime, r.bestDate) = (bestTime, bestDate)
        default:
            (r.bestTime, r.bestDate) = o.bestTime < bestTime ? (o.bestTime, o.bestDate) : (bestTime, bestDate)
        }
        r.bestStreak = max(r.bestStreak, r.streak)
        r.rankedBestTime = [rankedBestTime, o.rankedBestTime].filter { $0 > 0 }.min() ?? 0
        r.rankedPerfect = max(rankedPerfect, o.rankedPerfect)
        r.rankedStreak = newer.rankedStreak
        r.rankedBestStreak = max(rankedBestStreak, o.rankedBestStreak, r.rankedStreak)
        return r
    }
}

extension Records {
    /// This device's records and another copy's, as one.
    public func merged(with o: Records) -> Records {
        let reset = max(resetAt, o.resetAt)
        let here = after(reset), there = o.after(reset)
        var r = here
        r.resetAt = reset
        for lv in Level.allCases { r[lv] = here[lv].merged(with: there[lv]) }

        var seen = Set<HistoryEntry>()
        let all = (here.history + there.history).filter { seen.insert($0).inserted }
        // stable: entries of the same day keep their order, this device's first
        let ordered = all.enumerated().sorted { a, b in
            let ka = (a.element.d, a.element.at ?? 0), kb = (b.element.d, b.element.at ?? 0)
            return ka == kb ? a.offset < b.offset : ka < kb
        }.map(\.element)
        r.history = Array(ordered.suffix(Self.historyLimit))

        for (date, theirs) in there.daily {
            if let mine = r.daily[date], mine.score >= theirs.score { continue }
            r.daily[date] = theirs
        }
        for (k, day) in o.trophies where r.trophies[k].map({ day < $0 }) ?? true {
            r.trophies[k] = day
        }
        return r
    }

    /// This copy as it stands after a reset at `reset`: unchanged if it already knows about it,
    /// otherwise without its stats and the games it played before.
    private func after(_ reset: Double) -> Records {
        guard resetAt < reset else { return self }
        var r = self
        for lv in Level.allCases { r[lv] = LevelStats() }
        r.history = history.filter { ($0.at ?? 0) > reset }
        r.resetAt = reset
        return r
    }
}
