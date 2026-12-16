// Solver.swift
// Backtracking solver with bitmasks (MRV heuristic), port of engine.js countSolutions.

/// Counts solutions up to `limit` (engine.js countSolutions).
public func countSolutions(_ grid: [Int], limit: Int = 2) -> Int {
    var none: Mulberry32? = nil
    return countSolutions(grid, limit: limit, rng: &none).count
}

/// With `rng`, digits are tried in a shuffled order (used to build a random full grid).
/// Also returns the first solution found.
func countSolutions(_ grid: [Int], limit: Int, rng: inout Mulberry32?) -> (count: Int, first: [Int]?) {
    var order: [Int]? = nil
    if rng != nil {
        var digits = Array(1...9)
        shuffle(&digits, &rng!)
        order = digits
    }
    var search = Search(grid: grid, limit: limit, order: order)
    guard search.valid else { return (0, nil) }
    _ = search.rec()
    return (search.count, search.first)
}

/// Solves a grid; nil when it has no solution.
public func solve(_ grid: [Int]) -> [Int]? {
    var none: Mulberry32? = nil
    return countSolutions(grid, limit: 1, rng: &none).first
}

/// A random full grid, as engine.js fullSolution.
func fullSolution(_ rng: inout Mulberry32) -> [Int] {
    var r: Mulberry32? = rng
    let result = countSolutions([Int](repeating: 0, count: 81), limit: 1, rng: &r)
    rng = r!
    return result.first ?? [Int](repeating: 0, count: 81)
}

private struct Search {
    var g: [Int]
    var rows = [Int](repeating: 0, count: 9)
    var cols = [Int](repeating: 0, count: 9)
    var boxes = [Int](repeating: 0, count: 9)
    let limit: Int
    let order: [Int]
    var count = 0
    var first: [Int]? = nil
    var valid = true

    init(grid: [Int], limit: Int, order: [Int]?) {
        g = grid
        self.limit = limit
        self.order = order ?? Array(1...9)
        for i in 0..<81 {
            let v = g[i]
            if v == 0 { continue }
            let b = bit(v)
            if (rows[rowOf[i]] | cols[colOf[i]] | boxes[boxOf[i]]) & b != 0 {
                valid = false
                return
            }
            rows[rowOf[i]] |= b
            cols[colOf[i]] |= b
            boxes[boxOf[i]] |= b
        }
    }

    /// Returns true when the search should stop (limit reached).
    mutating func rec() -> Bool {
        var best = -1
        var bestMask = 0
        var bestN = 10
        for i in 0..<81 {
            if g[i] != 0 { continue }
            let m = ~(rows[rowOf[i]] | cols[colOf[i]] | boxes[boxOf[i]]) & allDigits
            let n = popcount(m)
            if n == 0 { return false }
            if n < bestN {
                best = i
                bestMask = m
                bestN = n
                if n == 1 { break }
            }
        }
        if best == -1 {
            if count == 0 { first = g }
            count += 1
            return count >= limit
        }
        let r = rowOf[best], c = colOf[best], bx = boxOf[best]
        for d in order {
            let b = bit(d)
            if bestMask & b == 0 { continue }
            g[best] = d
            rows[r] |= b
            cols[c] |= b
            boxes[bx] |= b
            let stop = rec()
            g[best] = 0
            rows[r] &= ~b
            cols[c] &= ~b
            boxes[bx] &= ~b
            if stop { return true }
        }
        return false
    }
}
