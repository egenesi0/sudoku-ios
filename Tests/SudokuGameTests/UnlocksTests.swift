// UnlocksTests.swift
// Locked levels open as on Android (Unlocks.swift).

import Testing
import SudokuEngine
@testable import SudokuGame

@Suite struct UnlocksTests {
    private func records(_ wins: [Level: Int], trophies: [String: String] = [:]) -> Records {
        var r = Records(trophies: trophies)
        for (lv, n) in wins { r[lv].won = n }
        return r
    }

    @Test func easyAndMediumStartOpen() {
        for lv in Level.allCases {
            #expect(Unlocks.isOpen(lv, [:]) == (lv == .easy || lv == .medium))
        }
    }

    @Test func winsOpenTheNextLevelOnly() {
        var r = records([.medium: 1])
        #expect(Unlocks.grant(&r, today: "2026-12-19").isEmpty)
        r[.medium].won = 2
        #expect(Unlocks.grant(&r, today: "2026-12-19") == [.hard])
        #expect(r.trophies["hard"] == "2026-12-19")
        #expect(Unlocks.grant(&r, today: "2026-12-20").isEmpty)
        #expect(Unlocks.progress(.expert, r) == 0)
    }

    @Test func earlierWinsOpenEverythingDueInOrder() {
        var r = records([.medium: 30, .hard: 4, .expert: 10, .master: 3])
        #expect(Unlocks.grant(&r, today: "2026-12-19") == [.hard, .expert, .master])
        #expect(Unlocks.progress(.extreme, r) == 3)
        #expect(!Unlocks.isOpen(.extreme, r.trophies))
    }

    @Test func aLevelNeedsTheOneBeforeItOpen() {
        // expert wins (say, from dailies) don't open master while expert is still locked
        var r = records([.expert: 20])
        #expect(Unlocks.grant(&r, today: "2026-12-19").isEmpty)
    }

    @Test func unlocksSurviveResetAndMergeKeepingTheEarlierDay() {
        var r = records([.medium: 2])
        Unlocks.grant(&r, today: "2026-12-10")
        r.resetStats()
        #expect(Unlocks.isOpen(.hard, r.trophies))
        let other = Records(trophies: ["hard": "2026-12-05", "month:2026-11": "2026-12-01"])
        let merged = r.merged(with: other)
        #expect(merged.trophies == ["hard": "2026-12-05", "month:2026-11": "2026-12-01"])
        #expect(other.merged(with: r).trophies == merged.trophies)
    }
}
