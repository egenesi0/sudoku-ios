// Hint.swift
// The next hint for a game: a wrong number to fix, a logical step, or (when none is left) the
// pencil marks of every empty cell. Port of findHint, spendHint and placeHint in game.js.

import SudokuEngine

public struct Hint: Equatable, Sendable {
    public enum Kind: String, Equatable, Sendable {
        case wrong, naked
        case hiddenRow = "hidden-row"
        case hiddenCol = "hidden-col"
        case hiddenBox = "hidden-box"
        case advanced, notes
    }

    public var kind: Kind
    /// -1 for `notes`.
    public var cell: Int
    public var digit: Int
    /// The unit of a hidden single (0-26).
    public var unit: Int?
    /// The candidates the solver had (or the pencil marks to fill, for `notes`).
    public var marks: [Int]
    /// For `notes`: some empty cell's notes differ from `marks`, so filling them changes something.
    public var fill: Bool

    /// Filled cells that explain the step, and the empty cells of the unit that lost the digit.
    public var blockers: [Int] = []
    public var region: [Int] = []
}

extension Game {
    /// Works out the next hint without changing anything. `selected` is the selected cell or -1.
    public func findHint(selected: Int) -> Hint {
        // a wrong number on the board is the first thing worth pointing out
        if let wrong = (0..<81).first(where: { values[$0] != 0 && puzzle[$0] == 0 && values[$0] != solution[$0] }),
           selected < 0 || selected == wrong || values[selected] == 0 || values[selected] == solution[selected] {
            return Hint(kind: .wrong, cell: wrong, digit: solution[wrong], unit: nil, marks: [], fill: false)
        }
        let known = self.known
        let prefer = selected >= 0 && known[selected] == 0 ? selected : -1
        if let step = nextStep(known, prefer: prefer) {
            let kind: Hint.Kind = step.tech > 1 ? .advanced : Hint.Kind(rawValue: step.kind.rawValue) ?? .naked
            let ex = explainStep(known, step)
            return Hint(kind: kind, cell: step.cell, digit: step.digit, unit: step.unit, marks: step.marks,
                        fill: false, blockers: ex.blockers, region: ex.region)
        }
        let marks = pencilMarks(known)
        let stale = (0..<81).contains { values[$0] == 0 && notes[$0] != marks[$0] }
        return Hint(kind: .notes, cell: -1, digit: 0, unit: nil, marks: marks, fill: stale)
    }

    /// Whether this hint uses up one of the game's hints: a notes hint with nothing to fill doesn't.
    public func costs(_ h: Hint) -> Bool { !(h.kind == .notes && !h.fill) }

    /// Uses up one hint; the hinted cell won't score.
    public mutating func spend(_ h: Hint) {
        if h.cell >= 0 { scored[h.cell] = 1 }
        hints -= 1
    }

    /// Carries out a hint: fills the notes, or places the number (clearing a wrong one first).
    public mutating func apply(_ h: Hint, settings: GameSettings) -> PlaceOutcome {
        guard !isOver else { return .ignored }
        if h.kind == .notes {
            fillNotes(h.marks)
            return .ignored
        }
        if h.kind == .wrong { values[h.cell] = 0 }
        return place(h.cell, h.digit, settings: settings, fromHint: true)
    }
}
