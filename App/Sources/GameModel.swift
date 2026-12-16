import Observation
import SudokuEngine

/// One game in progress: the puzzle, what the player has filled in, and mistakes.
/// M1 keeps only what a bare playable board needs; notes, hints, undo and scoring come in M2.
@MainActor
@Observable
final class GameModel {
    static let maxMistakes = 3

    private(set) var level: Level
    private(set) var seed: UInt32
    private(set) var puzzle: [Int]
    private(set) var solution: [Int]
    private(set) var values: [Int]
    private(set) var mistakes = 0
    var selected: Int?

    init(puzzle p: Puzzle) {
        level = p.level
        seed = p.seed
        puzzle = p.puzzle
        solution = p.solution
        values = p.puzzle
    }

    convenience init(level: Level, seed: UInt32? = nil) {
        self.init(puzzle: generate(level, seed: seed ?? UInt32.random(in: .min ... .max)))
    }

    func start(_ p: Puzzle) {
        level = p.level
        seed = p.seed
        puzzle = p.puzzle
        solution = p.solution
        values = p.puzzle
        mistakes = 0
        selected = nil
    }

    var isSolved: Bool { values == solution }
    var isLost: Bool { mistakes >= Self.maxMistakes }
    var isOver: Bool { isSolved || isLost }
    /// The player has filled in something and the game isn't over: starting another loses it.
    var isInProgress: Bool { !isOver && values != puzzle }

    func isGiven(_ i: Int) -> Bool { puzzle[i] != 0 }
    func isWrong(_ i: Int) -> Bool { values[i] != 0 && values[i] != solution[i] }

    /// Correct copies of a digit still to place.
    func remaining(_ d: Int) -> Int {
        9 - (0..<81).filter { values[$0] == d && solution[$0] == d }.count
    }

    func place(_ d: Int) {
        guard let i = selected, !isGiven(i), !isOver, values[i] != solution[i] else { return }
        values[i] = d
        if d != solution[i] { mistakes += 1 }
    }

    func erase() {
        guard let i = selected, !isGiven(i), !isOver else { return }
        values[i] = 0
    }

    /// Fills the first `count` empty cells correctly and selects the next one (CI screenshots).
    func playDemo(moves count: Int) {
        let empty = (0..<81).filter { values[$0] == 0 }
        for i in empty.prefix(count) { values[i] = solution[i] }
        selected = empty.dropFirst(count).first
    }
}
