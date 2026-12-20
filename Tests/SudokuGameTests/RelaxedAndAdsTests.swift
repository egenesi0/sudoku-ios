// RelaxedAndAdsTests.swift
// Relaxed games (Show mistakes or Mistake limit off at some point) and the rewarded videos' extra
// hints and continues: saved like the web game's `adHints`, `adContinues` and `relaxed`, missing
// in older saves, and relaxed games kept out of the leaderboards and skill achievements.

import Foundation
import Testing
import SudokuEngine
@testable import SudokuGame

@Suite struct RelaxedAndAdsTests {
    let settings = GameSettings()

    func solve(_ g: inout Game) {
        for i in 0..<81 where g.values[i] == 0 { _ = g.place(i, g.solution[i], settings: settings) }
    }

    // MARK: Relaxed flag

    @Test func settingsMakeAGameRelaxed() {
        var s = GameSettings()
        #expect(!s.isRelaxed)
        s.autoCheck = false
        #expect(s.isRelaxed)
        s.autoCheck = true; s.mistakeLimit = false
        #expect(s.isRelaxed)
        s.mistakeLimit = true; s.timer = false; s.highlightArea = false
        #expect(!s.isRelaxed)
    }

    @Test func relaxedIsStickyForTheRestOfTheGame() {
        var g = Game.new(.easy, seed: 1)
        #expect(!g.relaxed)
        let changed1 = g.note(settings)
        #expect(!changed1)
        var off = settings
        off.mistakeLimit = false
        let changed2 = g.note(off)
        #expect(changed2)
        #expect(g.relaxed)
        // turning it back on doesn't undo it
        let changed3 = g.note(settings)
        #expect(!changed3)
        #expect(g.relaxed)
        // a new game or a restart takes the settings it starts with
        #expect(Game.new(.easy, seed: 1, relaxed: true).relaxed)
        #expect(Game.daily("2026-12-16", relaxed: true)?.relaxed == true)
        g.restart(relaxed: false)
        #expect(!g.relaxed)
    }

    @Test func aWonGameStaysAsItWas() {
        var g = Game.new(.easy, seed: 2)
        solve(&g)
        _ = g.finishWin()
        var off = settings
        off.autoCheck = false
        let changed4 = g.note(off)
        #expect(!changed4)
        #expect(!g.relaxed)
    }

    // MARK: Saves

    @Test func olderSavesDecodeWithDefaults() throws {
        var g = Game.new(.medium, seed: 3)
        g.hints = 0
        let data = try JSONEncoder().encode(g)
        var obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        #expect(obj["adHints"] as? Int == 0)
        #expect(obj["adContinues"] as? Int == 0)
        #expect(obj["relaxed"] as? Bool == false)
        obj["adHints"] = nil
        obj["adContinues"] = nil
        obj["relaxed"] = nil
        let old = try JSONDecoder().decode(Game.self, from: JSONSerialization.data(withJSONObject: obj))
        #expect(old.adHints == 0 && old.adContinues == 0 && !old.relaxed)
        #expect(old == g)
    }

    @Test func newFieldsRoundTrip() throws {
        var g = Game.new(.hard, seed: 4, relaxed: true)
        g.hints = 0
        g.earnAdHint()
        let back = try JSONDecoder().decode(Game.self, from: JSONEncoder().encode(g))
        #expect(back.adHints == 1 && back.hints == 1 && back.relaxed)
        #expect(back == g)
    }

    @Test func statsFromBeforeRankedDecodeAtZero() throws {
        let json = #"{"started":3,"won":2,"perfect":1,"bestTime":200,"bestDate":"2026-01-01","totalTime":500,"streak":2,"bestStreak":2,"bestScore":900}"#
        let s = try JSONDecoder().decode(LevelStats.self, from: Data(json.utf8))
        #expect(s.bestTime == 200 && s.rankedBestTime == 0 && s.rankedPerfect == 0)
        #expect(s.rankedStreak == 0 && s.rankedBestStreak == 0)
    }

    // MARK: Rewarded videos

    @Test func videoHintsOnlyOnceTheFreeOnesAreUsedAndAtMostThree() {
        var g = Game.new(.easy, seed: 5)
        #expect(!g.canEarnAdHint)
        g.earnAdHint()
        #expect(g.hints == GameRules.hintsPerGame && g.adHints == 0)
        g.hints = 0
        for n in 1...GameRules.adHintsPerGame {
            #expect(g.canEarnAdHint)
            g.earnAdHint()
            #expect(g.adHints == n && g.hints == 1)
            g.hints = 0  // spent
        }
        #expect(!g.canEarnAdHint && g.adHintsLeft == 0)
        g.earnAdHint()
        #expect(g.hints == 0 && g.adHints == GameRules.adHintsPerGame)
        g.restart()
        #expect(g.adHints == 0 && g.hints == GameRules.hintsPerGame)
    }

    @Test func videoContinueIsTheSecondChanceOncePerGame() {
        var g = Game.new(.easy, seed: 6)
        g.continueAfterAd()
        #expect(g.adContinues == 0)  // not lost
        let i = (0..<81).first { g.values[$0] == 0 }!
        for d in (1...9).filter({ $0 != g.solution[i] }).prefix(3) { _ = g.place(i, d, settings: settings) }
        #expect(g.lost)
        g.continueAfterAd()
        #expect(!g.lost && g.second && g.adContinues == 1 && g.mistakes == GameRules.maxMistakes - 1)
        #expect(!g.relaxed)
        let other = (1...9).first { $0 != g.solution[i] && $0 != g.values[i] }!
        _ = g.place(i, other, settings: settings)
        #expect(g.lost && !g.canTakeSecondChance)
        g.continueAfterAd()
        #expect(g.lost && g.adContinues == 1)
    }

    // MARK: Leaderboards and achievements

    func won(relaxed: Bool, time: Int, seed: UInt32 = 7, into r: inout Records) -> Game {
        var g = Game.new(.hard, seed: seed, relaxed: relaxed)
        g.time = time
        solve(&g)
        let bonus = g.finishWin()
        _ = r.won(g, bonus: bonus, today: "2026-12-20")
        return g
    }

    @Test func relaxedWinsCountLocallyButNotForGameCenter() {
        var r = Records()
        let g = won(relaxed: true, time: 400, into: &r)
        #expect(r[.hard].won == 1 && r[.hard].perfect == 1 && r[.hard].bestTime == 400 && r[.hard].streak == 1)
        #expect(r[.hard].rankedBestTime == 0 && r[.hard].rankedPerfect == 0 && r[.hard].rankedStreak == 0)
        #expect(GameCenterGoals.scores(r).isEmpty)
        let p = GameCenterGoals.progress(r)
        #expect(p[GameCenterGoals.win(.hard)] == nil)
        #expect(p[GameCenterGoals.perfect] == nil)
        #expect(p[GameCenterGoals.streak5] == nil)
        #expect(p[GameCenterGoals.wins10] == 10)  // wins in total count every game
        #expect(GameCenterGoals.earned(by: g).isEmpty)
    }

    @Test func rankedWinsReachGameCenter() {
        var r = Records()
        _ = won(relaxed: true, time: 300, into: &r)
        let g = won(relaxed: false, time: 500, into: &r)
        #expect(r[.hard].bestTime == 300 && r[.hard].rankedBestTime == 500)
        #expect(r[.hard].streak == 2 && r[.hard].rankedStreak == 1)
        #expect(GameCenterGoals.scores(r)[GameCenterGoals.bestTimeLeaderboard(.hard)] == 500)
        let p = GameCenterGoals.progress(r)
        #expect(p[GameCenterGoals.win(.hard)] == 100)
        #expect(p[GameCenterGoals.perfect] == 100)
        #expect(p[GameCenterGoals.streak5] == 20)
        #expect(GameCenterGoals.earned(by: g) == [GameCenterGoals.noHints])
        // a loss ends both streaks
        r.ended(Game.new(.hard, seed: 8), .lost, today: "2026-12-20")
        #expect(r[.hard].streak == 0 && r[.hard].rankedStreak == 0 && r[.hard].rankedBestStreak == 1)
    }

    @Test func videoHintsAreNotAWinWithoutHints() {
        var g = Game.new(.easy, seed: 9)
        g.won = true
        g.hints = 0
        g.earnAdHint()  // not active any more: nothing
        g.adHints = 1
        g.hints = GameRules.hintsPerGame
        #expect(GameCenterGoals.earned(by: g).isEmpty)
    }

    @Test func rankedStatsMergeLikeTheOthers() {
        var a = LevelStats(); a.rankedBestTime = 0; a.rankedPerfect = 2; a.rankedStreak = 4; a.rankedBestStreak = 4; a.m = 100
        var b = LevelStats(); b.rankedBestTime = 610; b.rankedPerfect = 1; b.rankedStreak = 0; b.rankedBestStreak = 3; b.m = 200
        let r = a.merged(with: b)
        #expect(r.rankedBestTime == 610 && r.rankedPerfect == 2)
        #expect(r.rankedStreak == 0 && r.rankedBestStreak == 4)
        var c = b; c.rankedBestTime = 580
        #expect(b.merged(with: c).rankedBestTime == 580)
        #expect(c.merged(with: b).rankedBestTime == 580)
    }
}
