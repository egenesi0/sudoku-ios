// SyncTests.swift
// Two copies of the saved data merge the way CloudSync expects (Sync.swift).

import Foundation
import Testing
import SudokuEngine
@testable import SudokuGame

@Suite struct SyncTests {
    func entry(_ d: String, _ t: Int, at: Double? = nil) -> HistoryEntry {
        HistoryEntry(d: d, lv: .easy, t: t, s: 100, m: 0, r: .won, at: at)
    }

    func day(_ i: Int) -> String { String(format: "2026-%02d-%02d", 1 + i / 28, i % 28 + 1) }

    @Test func newestStampWins() {
        let a = Stamped(1, at: 10), b = Stamped(2, at: 20)
        #expect(a.newest(b).value == 2)
        #expect(b.newest(a).value == 2)
        // a cleared value that is newer still wins
        let cleared = Stamped<Int>(nil, at: 30)
        #expect(b.newest(cleared).value == nil)
    }

    @Test func statsNeverGoDownAndStreakComesFromNewer() {
        var a = LevelStats(); a.started = 10; a.won = 8; a.bestTime = 300; a.bestDate = "2026-12-01"; a.streak = 5; a.bestStreak = 5; a.m = 100
        var b = LevelStats(); b.started = 12; b.won = 7; b.bestTime = 250; b.bestDate = "2026-12-10"; b.streak = 0; b.bestStreak = 3; b.m = 200
        let r = a.merged(with: b)
        #expect(r.started == 12 && r.won == 8)
        #expect(r.bestTime == 250 && r.bestDate == "2026-12-10")
        #expect(r.streak == 0 && r.bestStreak == 5)
        #expect(r.m == 200)
        #expect(b.merged(with: a) == r)
    }

    @Test func bestTimeIgnoresZero() {
        var a = LevelStats(); a.bestTime = 0
        var b = LevelStats(); b.bestTime = 400; b.bestDate = "2026-11-02"
        #expect(a.merged(with: b).bestTime == 400)
        #expect(b.merged(with: a).bestTime == 400)
    }

    @Test func historyIsAUnionInOrder() {
        let x = entry("2026-12-01", 100, at: 1), y = entry("2026-12-02", 200, at: 2), z = entry("2026-12-02", 300, at: 3)
        let a = Records(history: [x, y]), b = Records(history: [x, z])
        #expect(a.merged(with: b).history == [x, y, z])
        #expect(b.merged(with: a).history == [x, y, z])
        // 1.x entries without a time sort by day
        let old = entry("2026-11-30", 50)
        #expect(a.merged(with: Records(history: [old])).history == [old, x, y])
    }

    @Test func historyKeepsTheLast50() {
        let a = Records(history: (0..<40).map { entry(day($0), $0, at: Double($0)) })
        let b = Records(history: (40..<70).map { entry(day($0), $0, at: Double($0)) })
        let h = a.merged(with: b).history
        #expect(h.count == Records.historyLimit)
        #expect(h.last?.t == 69)
    }

    @Test func dailiesUnionKeepsHigherScore() {
        let a = Records(daily: ["2026-12-01": DailyResult(time: 500, score: 900, level: .easy)])
        let b = Records(daily: ["2026-12-01": DailyResult(time: 400, score: 1200, level: .easy),
                                "2026-12-02": DailyResult(time: 600, score: 800, level: .medium)])
        let r = a.merged(with: b)
        #expect(r.daily.count == 2)
        #expect(r.daily["2026-12-01"]?.score == 1200)
        #expect(r.merged(with: r) == r)
    }

    @Test func oneXStatsDecodeWithoutStamp() throws {
        let json = #"{"started":3,"won":2,"perfect":1,"bestTime":200,"bestDate":"2026-01-01","totalTime":500,"streak":1,"bestStreak":2,"bestScore":900}"#
        let s = try JSONDecoder().decode(LevelStats.self, from: Data(json.utf8))
        #expect(s.won == 2 && s.m == nil)
    }
}

@Suite struct ResetAndBackupTests {
    private func won(_ level: Level, _ n: Int) -> LevelStats {
        var s = LevelStats()
        s.started = n
        s.won = n
        s.m = 1
        return s
    }

    @Test func resetClearsStatsAndHistoryButKeepsDailies() {
        var r = Records(stats: ["easy": won(.easy, 4)],
                        history: [HistoryEntry(d: "2026-12-01", lv: .easy, t: 300, s: 900, m: 0, r: .won, daily: nil, at: 100)],
                        daily: ["2026-12-01": DailyResult(time: 300, score: 900, level: .easy)])
        r.resetStats()
        #expect(r[.easy] == LevelStats())
        #expect(r.history.isEmpty)
        #expect(r.daily.count == 1)
        #expect(r.resetAt > 0)
    }

    @Test func newestResetWinsInBothDirections() {
        let before = HistoryEntry(d: "2026-12-01", lv: .easy, t: 300, s: 900, m: 0, r: .won, daily: nil, at: 100)
        let after = HistoryEntry(d: "2026-12-02", lv: .easy, t: 280, s: 950, m: 0, r: .won, daily: nil, at: 700)
        // the other device never saw the reset at 500, and played one game since
        let old = Records(stats: ["easy": won(.easy, 9)], history: [before, after])
        let fresh = Records(stats: [:], history: [], resetAt: 500)
        for merged in [fresh.merged(with: old), old.merged(with: fresh)] {
            #expect(merged.resetAt == 500)
            #expect(merged[.easy].won == 0)
            #expect(merged.history == [after])
        }
        // two copies that both know the reset merge as before
        let both = Records(stats: ["easy": won(.easy, 2)], resetAt: 500)
        #expect(both.merged(with: fresh)[.easy].won == 2)
    }

    @Test func backupRoundTripsAndMatchesTheWebFormat() throws {
        let values = ["sudoku:settings": "{\"timer\":false}", "sudoku:daily": "{}", "appearance": "dark"]
        let file = Backup.file(values)
        let object = try #require(try JSONSerialization.jsonObject(with: file) as? [String: Any])
        #expect(object["app"] as? String == "sudoku")
        #expect(object["version"] as? Int == 1)
        #expect(Backup.values(in: file) == ["sudoku:settings": "{\"timer\":false}", "sudoku:daily": "{}"])
    }

    @Test func notABackup() {
        #expect(Backup.values(in: Data("{\"app\":\"other\",\"data\":{}}".utf8)) == nil)
        #expect(Backup.values(in: Data("nope".utf8)) == nil)
        let web = Data("{\"app\":\"sudoku\",\"version\":1,\"data\":{\"sudoku:stats\":\"{}\",\"sudoku:x\":3,\"other\":\"a\"}}".utf8)
        #expect(Backup.values(in: web) == ["sudoku:stats": "{}"])
    }
}
