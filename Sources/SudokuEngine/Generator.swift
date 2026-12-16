// Generator.swift
// Seeded puzzle generator, port of engine.js LEVELS and generate.

/// The six levels, easiest first.
public enum Level: String, CaseIterable, Codable, Sendable {
    case easy, medium, hard, expert, master, extreme

    /// Target clue count, technique range, base score and generator attempts (engine.js LEVELS).
    public var config: LevelConfig {
        switch self {
        case .easy: LevelConfig(givens: 40, maxTech: 1, minTech: 1, base: 10, attempts: 2)
        case .medium: LevelConfig(givens: 33, maxTech: 1, minTech: 1, base: 20, attempts: 3)
        case .hard: LevelConfig(givens: 29, maxTech: 2, minTech: 2, base: 35, attempts: 30)
        case .expert: LevelConfig(givens: 26, maxTech: 3, minTech: 3, base: 50, attempts: 40)
        case .master: LevelConfig(givens: 24, maxTech: 5, minTech: 4, base: 70, attempts: 10)
        case .extreme: LevelConfig(givens: 22, maxTech: 5, minTech: 5, base: 90, attempts: 12)
        }
    }
}

public struct LevelConfig: Equatable, Sendable {
    public var givens: Int
    public var maxTech: Int
    public var minTech: Int
    public var base: Int
    public var attempts: Int
}

/// A generated puzzle.
public struct Puzzle: Equatable, Sendable {
    public var puzzle: [Int]
    public var solution: [Int]
    /// Hardest technique needed (grade with maxTech 4; 5 = beyond).
    public var tech: Int
    public var givens: Int
    public var level: Level
    public var seed: UInt32
}

/// Generates a puzzle with a unique solution for `level`. The same seed gives the same
/// puzzle as the web game's generate(level, seed).
public func generate(_ level: Level = .easy, seed: UInt32 = UInt32.random(in: .min ... .max)) -> Puzzle {
    let L = level.config
    var rng = Mulberry32(seed: seed)
    var best: (puzzle: [Int], solution: [Int], tech: Int, givens: Int)? = nil

    for _ in 0..<L.attempts {
        let solution = fullSolution(&rng)
        var puzzle = solution
        var order = Array(0..<81)
        shuffle(&order, &rng)
        var givens = 81
        var tech = 1

        // Remove clues while the puzzle stays unique and within the level's techniques;
        // past the target count keep going (a little) until it is hard enough.
        for i in order {
            if givens <= L.givens && (tech >= L.minTech || givens <= L.givens - 4) { break }
            let v = puzzle[i]
            puzzle[i] = 0
            if countSolutions(puzzle, limit: 2) != 1 {
                puzzle[i] = v
                continue
            }
            if L.maxTech < 5 {
                let t = grade(puzzle, maxTech: L.maxTech)
                if t > L.maxTech {
                    puzzle[i] = v
                    continue
                }
                tech = t
            }
            givens -= 1
        }

        tech = grade(puzzle)
        let fits = tech >= L.minTech && tech <= L.maxTech && givens <= L.givens + 3
        if fits {
            return Puzzle(puzzle: puzzle, solution: solution, tech: tech, givens: givens, level: level, seed: seed)
        }
        if let b = best {
            let closer = abs(min(tech, L.maxTech) - L.minTech) < abs(min(b.tech, L.maxTech) - L.minTech)
            if closer || (b.tech == tech && givens < b.givens) { best = (puzzle, solution, tech, givens) }
        } else {
            best = (puzzle, solution, tech, givens)
        }
    }
    let b = best!
    return Puzzle(puzzle: b.puzzle, solution: b.solution, tech: b.tech, givens: b.givens, level: level, seed: seed)
}
