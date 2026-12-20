// GameCenterGoalsTests.swift
// Leaderboard scores and achievement progress come out of the records as App Store Connect
// expects (GameCenterGoals.swift), on Gregorian day arithmetic (DailyCalendar.swift).

import Foundation
import Testing
import SudokuEngine
@testable import SudokuGame

@Suite struct GameCenterGoalsTests {
    let solved = DailyResult(time: 600, score: 1000, level: .easy)

    func dailies(_ keys: [String]) -> [String: DailyResult] {
        Dictionary(uniqueKeysWithValues: keys.map { ($0, solved) })
    }

    @Test func dayNumbers() {
        #expect(DailyCalendar.dayNumber("1970-01-01") == 0)
        #expect(DailyCalendar.dayNumber("1969-12-31") == -1)
        #expect(DailyCalendar.dayNumber("2000-03-01") == 11017)
        #expect(DailyCalendar.dayNumber("2026-12-19") == 20806)
        #expect(DailyCalendar.dayNumber("2028-02-29") == 21243)
        #expect(DailyCalendar.dayNumber("2026-02-29") == nil)
        #expect(DailyCalendar.dayNumber("2026-13-01") == nil)
        #expect(DailyCalendar.dayNumber("2026-12") == nil)
        #expect(DailyCalendar.dayNumber("") == nil)
    }

    @Test func longestRunCrossesMonthsAndLeapDays() {
        #expect(DailyCalendar.longestRun([:]) == 0)
        #expect(DailyCalendar.longestRun(dailies(["2025-12-30", "2025-12-31", "2026-01-01", "2026-01-03"])) == 3)
        #expect(DailyCalendar.longestRun(dailies(["2028-02-28", "2028-02-29", "2028-03-01"])) == 3)
        #expect(DailyCalendar.longestRun(dailies(["2026-02-28", "2026-03-01", "2026-03-05", "2026-03-04"])) == 2)
    }

    @Test func completedMonthsNeedEveryDay() {
        let february = (1...28).map { String(format: "2026-02-%02d", $0) }
        let march = (1...30).map { String(format: "2026-03-%02d", $0) }  // the 31st is missing
        let leap = (1...28).map { String(format: "2028-02-%02d", $0) }  // the 29th is missing
        #expect(DailyCalendar.completedMonths(dailies(february + march + leap)) == ["2026-02"])
        let all = february + march + ["2026-03-31"] + leap + ["2028-02-29"]
        #expect(DailyCalendar.completedMonths(dailies(all)) == ["2028-02", "2026-03", "2026-02"])
    }

    @Test func nothingPlayedReportsNothing() {
        let r = Records()
        #expect(GameCenterGoals.progress(r).isEmpty)
        #expect(GameCenterGoals.scores(r).isEmpty)
    }

    @Test func progressFromRecords() {
        var r = Records()
        r[.hard].won = 7; r[.hard].perfect = 1; r[.hard].bestStreak = 3; r[.hard].bestTime = 905
        r[.hard].rankedPerfect = 1; r[.hard].rankedBestStreak = 3; r[.hard].rankedBestTime = 905
        r[.easy].won = 5; r[.easy].bestStreak = 6; r[.easy].bestTime = 301
        r[.easy].rankedBestStreak = 6; r[.easy].rankedBestTime = 301
        r.daily = dailies((1...10).map { String(format: "2026-11-%02d", $0) })
        let p = GameCenterGoals.progress(r)
        #expect(p[GameCenterGoals.win(.hard)] == 100)
        #expect(p[GameCenterGoals.win(.easy)] == 100)
        #expect(p[GameCenterGoals.win(.medium)] == nil)
        #expect(p[GameCenterGoals.perfect] == 100)
        #expect(p[GameCenterGoals.streak5] == 100)
        #expect(p[GameCenterGoals.streak10] == 60)
        #expect(p[GameCenterGoals.daily1] == 100)
        #expect(p[GameCenterGoals.daily7] == 100)
        #expect(abs((p[GameCenterGoals.daily30] ?? 0) - 100.0 / 3) < 0.001)
        #expect(p[GameCenterGoals.month] == nil)
        #expect(p[GameCenterGoals.wins10] == 100)
        #expect(p[GameCenterGoals.wins100] == 12)
        #expect(p[GameCenterGoals.wins500] == 2.4)
        #expect(p[GameCenterGoals.noHints] == nil)
        #expect(Set(p.keys).isSubset(of: GameCenterGoals.achievements))

        let s = GameCenterGoals.scores(r)
        #expect(s == [GameCenterGoals.bestTimeLeaderboard(.hard): 905,
                      GameCenterGoals.bestTimeLeaderboard(.easy): 301,
                      GameCenterGoals.dailyStreakLeaderboard: 10])
    }

    @Test func idsMatchAppStoreConnect() {
        #expect(GameCenterGoals.achievements.count == 17)
        #expect(Set(GameCenterGoals.achievements).count == 17)
        #expect(GameCenterGoals.achievements.first == "com.egenesio.sudoku.ach.win.easy")
        #expect(GameCenterGoals.achievements.last == "com.egenesio.sudoku.ach.wins500")
        #expect(GameCenterGoals.bestTimeLeaderboard(.extreme) == "com.egenesio.sudoku.best.extreme")
        #expect(GameCenterGoals.dailyStreakLeaderboard == "com.egenesio.sudoku.daily.streak")
    }

    @Test func winningWithoutHintsIsOnlyKnownAtTheWin() {
        var g = Game.new(.easy, seed: 1)
        #expect(GameCenterGoals.earned(by: g).isEmpty)  // not won yet
        g.won = true
        #expect(GameCenterGoals.earned(by: g) == [GameCenterGoals.noHints])
        g.hints -= 1
        #expect(GameCenterGoals.earned(by: g).isEmpty)
    }
}
