// VectorTests.swift
// The Swift engine must give exactly what sudoku-game's js/engine.js gives.
// Fixtures/vectors.json is written by sudoku-game's scripts/vectors.mjs
// (see scripts/update-vectors.sh); never edit it by hand.

import Foundation
import Testing
@testable import SudokuEngine

struct Vectors: Decodable {
    struct Hash: Decodable { let s: String; let h: UInt32 }
    struct Rng: Decodable { let seed: UInt32; let out: [Double] }
    struct Gen: Decodable { let level: String; let seed: UInt32; let puzzle: String; let solution: String; let tech: Int; let givens: Int }
    struct Day: Decodable { let date: String; let level: String; let seed: UInt32; let puzzle: String; let solution: String }
    struct Step: Decodable { let cell: Int; let digit: Int; let kind: String; let unit: Int?; let tech: Int; let marks: [Int] }
    struct Explain: Decodable { let blockers: [Int]; let region: [Int]; let pattern: Bool }
    struct StepCase: Decodable { let prefer: Int; let step: Step?; let explain: Explain? }
    struct Analyze: Decodable { let grid: String; let count: Int; let solve: String; let grade: [Int]; let marks: [Int]; let steps: [StepCase] }
    struct Count: Decodable { let grid: String; let limit2: Int; let limit10: Int }
    struct Cfg: Decodable { let givens: Int; let maxTech: Int; let minTech: Int; let base: Int; let attempts: Int }

    let levels: [String: Cfg]
    let dailyLevels: [String]
    let hashSeed: [Hash]
    let mulberry32: [Rng]
    let generate: [Gen]
    let daily: [Day]
    let analyze: [Analyze]
    let counts: [Count]

    static let shared: Vectors = {
        let url = Bundle.module.url(forResource: "vectors", withExtension: "json")!
        return try! JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }()
}

func grid(_ s: String) -> [Int] { s.map { Int(String($0))! } }
func text(_ g: [Int]) -> String { g.map(String.init).joined() }

@Suite struct VectorTests {
    let v = Vectors.shared

    @Test func levelTable() {
        #expect(Level.allCases.map(\.rawValue).sorted() == v.levels.keys.sorted())
        for level in Level.allCases {
            let js = v.levels[level.rawValue]!
            let c = level.config
            let swift: [Int] = [c.givens, c.maxTech, c.minTech, c.base, c.attempts]
            let web: [Int] = [js.givens, js.maxTech, js.minTech, js.base, js.attempts]
            #expect(swift == web, "\(level)")
        }
        #expect(Daily.levels.map(\.rawValue) == v.dailyLevels)
    }

    @Test func hashSeedMatches() {
        for c in v.hashSeed { #expect(SudokuEngine.hashSeed(c.s) == c.h, "\(c.s)") }
    }

    @Test func mulberry32Matches() {
        for c in v.mulberry32 {
            var rng = Mulberry32(seed: c.seed)
            for (i, expected) in c.out.enumerated() {
                #expect(rng.next() * 4294967296 == expected, "seed \(c.seed) output \(i)")
            }
        }
    }

    @Test func generatorMatches() {
        for c in v.generate {
            let p = SudokuEngine.generate(Level(rawValue: c.level)!, seed: c.seed)
            #expect(text(p.puzzle) == c.puzzle, "\(c.level) seed \(c.seed)")
            #expect(text(p.solution) == c.solution, "\(c.level) seed \(c.seed)")
            #expect(p.tech == c.tech && p.givens == c.givens, "\(c.level) seed \(c.seed)")
        }
    }

    @Test func dailyMatches() {
        for c in v.daily {
            #expect(Daily.level(for: c.date)?.rawValue == c.level, "\(c.date)")
            #expect(Daily.seed(for: c.date) == c.seed, "\(c.date)")
            let p = Daily.puzzle(for: c.date)!
            #expect(text(p.puzzle) == c.puzzle, "\(c.date)")
            #expect(text(p.solution) == c.solution, "\(c.date)")
        }
    }

    @Test func solverGraderAndHintsMatch() {
        for c in v.analyze {
            let g = grid(c.grid)
            #expect(countSolutions(g, limit: 2) == c.count, "\(c.grid)")
            #expect((solve(g).map(text) ?? "") == c.solve, "\(c.grid)")
            #expect((1...5).map { grade(g, maxTech: $0) } == c.grade, "\(c.grid)")
            #expect(pencilMarks(g) == c.marks, "\(c.grid)")
            for s in c.steps {
                let step = nextStep(g, prefer: s.prefer)
                guard let js = s.step else {
                    #expect(step == nil, "\(c.grid) prefer \(s.prefer)")
                    continue
                }
                guard let step else {
                    Issue.record("no step for \(c.grid) prefer \(s.prefer)")
                    continue
                }
                #expect(step.cell == js.cell && step.digit == js.digit && step.kind.rawValue == js.kind, "\(c.grid) prefer \(s.prefer)")
                #expect(step.unit == js.unit && step.tech == js.tech && step.marks == js.marks, "\(c.grid) prefer \(s.prefer)")
                let e = explainStep(g, step)
                #expect(e.blockers == s.explain!.blockers && e.region == s.explain!.region && e.pattern == s.explain!.pattern, "\(c.grid) prefer \(s.prefer)")
            }
        }
    }

    @Test func countEdgeCases() {
        for c in v.counts {
            #expect(countSolutions(grid(c.grid), limit: 2) == c.limit2)
            #expect(countSolutions(grid(c.grid), limit: 10) == c.limit10)
        }
    }
}
