// WidgetSnapshotTests.swift
// What the widgets read (WidgetSnapshot.swift).

import Foundation
import Testing
import SudokuEngine
@testable import SudokuGame

@Suite struct WidgetSnapshotTests {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Rome")!
        return c
    }

    private func day(_ key: String) -> Date {
        let p = key.split(separator: "-").map { Int($0)! }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 9))!
    }

    private func result() -> DailyResult { DailyResult(time: 600, score: 1500, level: .hard) }

    @Test func progressCountsOnlyRightCellsAndBoxes() {
        var g = Game.new(.easy, seed: 7)
        var s = WidgetSnapshot.Current(g)
        #expect(s.solved == 0 && s.left == s.toFill && s.toFill == 81 - 40)
        // fill box 0 right and one wrong cell elsewhere
        for k in 0..<9 {
            let i = (k / 3) * 9 + k % 3
            g.values[i] = g.solution[i]
        }
        let wrong = (0..<81).first { g.puzzle[$0] == 0 && $0 / 9 > 3 }!
        g.values[wrong] = g.solution[wrong] % 9 + 1
        s = WidgetSnapshot.Current(g)
        #expect(s.boxes[0])
        #expect(!s.boxes[(wrong / 27) * 3 + (wrong % 9) / 3])
        #expect(s.solved == (0..<9).filter { g.puzzle[($0 / 3) * 9 + $0 % 3] == 0 }.count)
        #expect(s.progress > 0 && s.progress < 1)
    }

    @Test func overGamesAreNotShown() {
        var g = Game.new(.easy, seed: 3)
        g.won = true
        let snap = WidgetSnapshot(game: g, records: Records(), since: "2026-11-01")
        #expect(snap.current == nil)
        #expect(snap.open == [.easy, .medium])
    }

    @Test func streakRunsToTodayOrYesterday() {
        var daily = ["2026-12-17": result(), "2026-12-18": result(), "2026-12-19": result()]
        var snap = WidgetSnapshot(current: nil, daily: daily, open: [])
        // today's still open: the run up to yesterday counts
        #expect(snap.streak(today: day("2026-12-20"), calendar: cal) == 3)
        daily["2026-12-20"] = result()
        snap.daily = daily
        #expect(snap.streak(today: day("2026-12-20"), calendar: cal) == 4)
        // a missed day breaks it
        #expect(snap.streak(today: day("2026-12-22"), calendar: cal) == 0)
    }

    @Test func monthCountAndOldDailiesDropped() {
        var r = Records()
        r.daily = ["2026-10-30": result(), "2026-12-01": result(), "2026-12-05": result()]
        let snap = WidgetSnapshot(game: nil, records: r, since: "2026-11-01")
        #expect(snap.daily.count == 2)
        let m = snap.month(today: day("2026-12-20"), calendar: cal)
        #expect(m.solved == 2 && m.days == 20)
    }

    @Test func dailyInProgressMatchesTheDay() {
        let g = Game.daily("2026-12-20")!
        let snap = WidgetSnapshot(game: g, records: Records(), since: "2026-11-01")
        #expect(snap.dailyInProgress("2026-12-20") != nil)
        #expect(snap.dailyInProgress("2026-12-21") == nil)
    }
}
