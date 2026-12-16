// Hints.swift
// Next deducible step and its explanation, port of engine.js nextStep and explainStep.

/// A number a person could place next, and how it is found.
public struct HintStep: Equatable, Sendable {
    public var cell: Int
    public var digit: Int
    public var kind: StepKind
    /// The unit (0-26) for hidden singles; nil for naked singles.
    public var unit: Int?
    /// Hardest technique used for eliminations before this step (1-4).
    public var tech: Int
    /// The candidates the solver had when it placed the number (after any eliminations).
    public var marks: [Int]
}

/// Finds the next placement a person could deduce, preferring the cell `prefer` (-1 = none).
public func nextStep(_ grid: [Int], prefer: Int = -1) -> HintStep? {
    let s = LogicSolver(grid)
    var hardest = 1
    for _ in 0..<200 {
        // singles anywhere: if the preferred cell is one of them, pick it
        if prefer >= 0 && s.g[prefer] == 0 {
            let m = s.cand[prefer]
            if popcount(m) == 1 {
                return HintStep(cell: prefer, digit: lowDigit(m), kind: .naked, unit: nil, tech: hardest, marks: s.cand)
            }
            for u in [18 + boxOf[prefer], rowOf[prefer], 9 + colOf[prefer]] {
                for d in digitsOf(m) {
                    let b = bit(d)
                    let spots = units[u].filter { s.g[$0] == 0 && s.cand[$0] & b != 0 }
                    if spots.count == 1 {
                        return HintStep(cell: prefer, digit: d, kind: .hidden(unit: u), unit: u, tech: hardest, marks: s.cand)
                    }
                }
            }
        }
        var progressed = false
        for (level, run) in s.techniques {
            guard let step = run() else { continue }
            if case let .place(cell, digit, kind, unit) = step {
                return HintStep(cell: cell, digit: digit, kind: kind, unit: unit, tech: hardest, marks: s.cand)
            }
            if level > hardest { hardest = level }
            progressed = true
            break
        }
        if !progressed { return nil }
    }
    return nil
}

/// The filled cells that explain a placing step, and the empty cells the explanation is about.
public struct HintExplanation: Equatable, Sendable {
    /// Filled cells to point at.
    public var blockers: [Int]
    /// For hidden singles: the other empty cells of the unit that have lost the digit.
    public var region: [Int]
    /// True when a ruling out came from a pattern (pair, pointing, fish) with no single cell to show.
    public var pattern: Bool
}

/// engine.js explainStep. `known`: the correct numbers on the board (0 = empty).
///  - naked single: one filled cell for each other number that the target's row, column or
///    box rules out. Rows are tried first, then columns, then boxes.
///  - hidden single: region is the other empty cells of the unit that have lost the digit;
///    blockers is a small set of filled copies of the digit that stop all of them.
public func explainStep(_ known: [Int], _ step: HintStep) -> HintExplanation {
    let cell = step.cell
    let d = step.digit
    let marks = step.marks.count == 81 ? step.marks : candidatesOf(known)
    var blockers: [Int] = []
    var region: [Int] = []
    var pattern = false

    if let unit = step.unit {
        let open = units[unit].filter { known[$0] == 0 && $0 != cell }
        let lost = open.filter { marks[$0] & bit(d) == 0 }
        region.append(contentsOf: lost)
        let holders = (0..<81).filter { known[$0] == d }
        var uncovered = lost
        while !uncovered.isEmpty {
            var best = -1
            var bestN = 0
            for j in holders where !blockers.contains(j) {
                let n = uncovered.filter { peers[j].contains($0) }.count
                if n > bestN {
                    best = j
                    bestN = n
                }
            }
            if best < 0 {
                pattern = true
                break
            }
            blockers.append(best)
            uncovered = uncovered.filter { !peers[best].contains($0) }
        }
    } else {
        var order: [Int] = []
        for u in [units[rowOf[cell]], units[9 + colOf[cell]], units[18 + boxOf[cell]]] {
            for j in u where j != cell && !order.contains(j) { order.append(j) }
        }
        for e in 1...9 {
            if e == d || marks[cell] & bit(e) != 0 { continue }
            if let j = order.first(where: { known[$0] == e }) {
                blockers.append(j)
            } else {
                pattern = true
            }
        }
    }
    return HintExplanation(blockers: blockers, region: region, pattern: pattern)
}
