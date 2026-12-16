// EngineTests.swift
// Properties that hold for any seed, beyond the fixed vectors.

import Testing
@testable import SudokuEngine

@Suite struct EngineTests {
    @Test func tables() {
        #expect(units.count == 27 && units.allSatisfy { $0.count == 9 })
        #expect(peers.allSatisfy { $0.count == 20 })
    }

    @Test(arguments: Level.allCases)
    func puzzlesAreUniqueAndMatchTheirSolution(level: Level) {
        for seed in UInt32(1000)..<1010 {
            let p = generate(level, seed: seed)
            #expect(countSolutions(p.puzzle) == 1)
            #expect(solve(p.puzzle) == p.solution)
            #expect(p.puzzle.filter { $0 != 0 }.count == p.givens)
            for i in 0..<81 where p.puzzle[i] != 0 { #expect(p.puzzle[i] == p.solution[i]) }
        }
    }

    @Test func weekdays() {
        #expect(Daily.weekday("2025-01-01") == 3) // Wednesday
        #expect(Daily.weekday("2026-12-16") == 3)
        #expect(Daily.weekday("2024-02-29") == 4)
        #expect(Daily.weekday("nope") == nil)
    }

    @Test func hintOnSolvedGridIsNil() {
        let p = generate(.easy, seed: 7)
        #expect(nextStep(p.solution) == nil)
    }
}
