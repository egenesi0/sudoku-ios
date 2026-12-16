// LogicSolver.swift
// Human-style logical solver, port of engine.js makeSolver. Used to grade puzzles and to
// find and explain hints. Technique levels:
//   1 = naked / hidden singles
//   2 = locked candidates (pointing, claiming)
//   3 = naked / hidden pairs and triples
//   4 = X-wing, swordfish
//   5 = needs something beyond the above

/// How a placing step was found.
public enum StepKind: String, Codable, Sendable {
    case naked
    case hiddenRow = "hidden-row"
    case hiddenCol = "hidden-col"
    case hiddenBox = "hidden-box"

    static func hidden(unit: Int) -> StepKind { unit < 9 ? .hiddenRow : unit < 18 ? .hiddenCol : .hiddenBox }
}

/// A technique's result: a placement, or "some candidates were eliminated".
enum TechniqueResult {
    case place(cell: Int, digit: Int, kind: StepKind, unit: Int?)
    case eliminated
}

final class LogicSolver {
    var g: [Int]
    var cand: [Int]

    init(_ grid: [Int]) {
        g = grid
        cand = candidatesOf(grid)
    }

    func place(_ i: Int, _ d: Int) {
        g[i] = d
        cand[i] = 0
        let b = ~bit(d)
        for p in peers[i] { cand[p] &= b }
    }

    /// The techniques in the order engine.js tries them, with their level.
    var techniques: [(level: Int, run: () -> TechniqueResult?)] {
        [
            (1, nakedSingle),
            (1, hiddenSingle),
            (2, lockedCandidates),
            (3, subsets),
            (4, fish),
        ]
    }

    func nakedSingle() -> TechniqueResult? {
        for i in 0..<81 where g[i] == 0 && popcount(cand[i]) == 1 {
            return .place(cell: i, digit: lowDigit(cand[i]), kind: .naked, unit: nil)
        }
        return nil
    }

    // boxes first: that's how most people scan
    private static let hiddenOrder = Array(18..<27) + Array(0..<18)

    func hiddenSingle() -> TechniqueResult? {
        for u in Self.hiddenOrder {
            for d in 1...9 {
                let b = bit(d)
                var pos = -1
                var n = 0
                for i in units[u] {
                    if g[i] == d {
                        n = 2
                        break
                    }
                    if cand[i] & b != 0 {
                        pos = i
                        n += 1
                    }
                }
                if n == 1 { return .place(cell: pos, digit: d, kind: .hidden(unit: u), unit: u) }
            }
        }
        return nil
    }

    func lockedCandidates() -> TechniqueResult? {
        var changed = false
        for b in 0..<9 {
            let box = units[18 + b]
            for d in 1...9 {
                let m = bit(d)
                let cells = box.filter { cand[$0] & m != 0 }
                if cells.count < 2 { continue }
                // pointing
                let r = rowOf[cells[0]]
                let c = colOf[cells[0]]
                if cells.allSatisfy({ rowOf[$0] == r }) {
                    for i in units[r] where boxOf[i] != b && cand[i] & m != 0 {
                        cand[i] &= ~m
                        changed = true
                    }
                }
                if cells.allSatisfy({ colOf[$0] == c }) {
                    for i in units[9 + c] where boxOf[i] != b && cand[i] & m != 0 {
                        cand[i] &= ~m
                        changed = true
                    }
                }
            }
        }
        // claiming
        for u in 0..<18 {
            for d in 1...9 {
                let m = bit(d)
                let cells = units[u].filter { cand[$0] & m != 0 }
                if cells.count < 2 { continue }
                let bx = boxOf[cells[0]]
                if !cells.allSatisfy({ boxOf[$0] == bx }) { continue }
                for i in units[18 + bx] {
                    let inLine = u < 9 ? rowOf[i] == u : colOf[i] == u - 9
                    if !inLine && cand[i] & m != 0 {
                        cand[i] &= ~m
                        changed = true
                    }
                }
            }
        }
        return changed ? .eliminated : nil
    }

    func subsets() -> TechniqueResult? {
        var changed = false
        for unit in units {
            let empty = unit.filter { g[$0] == 0 }
            if empty.count < 3 { continue }
            for k in [2, 3] {
                // naked subsets: k cells whose candidates union has k digits
                combos(empty, k) { set in
                    var u = 0
                    for i in set { u |= self.cand[i] }
                    if popcount(u) != k { return }
                    for i in empty where !set.contains(i) && self.cand[i] & u != 0 {
                        self.cand[i] &= ~u
                        changed = true
                    }
                }
                // hidden subsets: k digits that only appear in the same k cells
                var digits: [Int] = []
                for d in 1...9 where empty.contains(where: { cand[$0] & bit(d) != 0 }) { digits.append(d) }
                combos(digits, k) { ds in
                    var dm = 0
                    for d in ds { dm |= bit(d) }
                    let cells = empty.filter { self.cand[$0] & dm != 0 }
                    if cells.count != k { return }
                    if !ds.allSatisfy({ d in cells.contains { self.cand[$0] & bit(d) != 0 } }) { return }
                    for i in cells where self.cand[i] & ~dm != 0 {
                        self.cand[i] &= dm
                        changed = true
                    }
                }
                if changed { return .eliminated }
            }
        }
        return nil
    }

    func fish() -> TechniqueResult? {
        for size in [2, 3] {
            for byRow in [true, false] {
                for d in 1...9 {
                    let m = bit(d)
                    var lines: [(l: Int, pos: Int)] = []
                    for l in 0..<9 {
                        var pos = 0
                        for i in units[byRow ? l : 9 + l] where cand[i] & m != 0 {
                            pos |= 1 << (byRow ? colOf[i] : rowOf[i])
                        }
                        let n = popcount(pos)
                        if n >= 2 && n <= size { lines.append((l, pos)) }
                    }
                    var changed = false
                    combos(lines, size) { set in
                        var u = 0
                        for s in set { u |= s.pos }
                        if popcount(u) != size { return }
                        let used = set.map(\.l)
                        for x in 0..<9 where u & (1 << x) != 0 {
                            for i in units[byRow ? 9 + x : x] {
                                let line = byRow ? rowOf[i] : colOf[i]
                                if !used.contains(line) && self.cand[i] & m != 0 {
                                    self.cand[i] &= ~m
                                    changed = true
                                }
                            }
                        }
                    }
                    if changed { return .eliminated }
                }
            }
        }
        return nil
    }
}

/// Calls `body` with every k-element combination of `array`, in engine.js's order.
func combos<T>(_ array: [T], _ k: Int, _ body: ([T]) -> Void) {
    var acc: [T] = []
    acc.reserveCapacity(k)
    func rec(_ start: Int) {
        if acc.count == k {
            body(acc)
            return
        }
        var i = start
        while i < array.count {
            acc.append(array[i])
            rec(i + 1)
            acc.removeLast()
            i += 1
        }
    }
    rec(0)
}

/// Runs the logical solver; returns the hardest technique needed (5 = stuck).
public func grade(_ grid: [Int], maxTech: Int = 4) -> Int {
    let s = LogicSolver(grid)
    var hardest = 1
    while true {
        if !s.g.contains(0) { return hardest }
        var progressed = false
        for (level, run) in s.techniques {
            if level > maxTech { break }
            guard let step = run() else { continue }
            if level > hardest { hardest = level }
            if case let .place(cell, digit, _, _) = step { s.place(cell, digit) }
            progressed = true
            break
        }
        if !progressed { return 5 }
    }
}
