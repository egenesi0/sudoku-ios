// Board.swift
// Port of the lookup tables and bit helpers at the top of sudoku-game's js/engine.js.
// Boards are arrays of 81 ints, 0 = empty. Digit d is bit 1 << (d - 1).

/// Candidate mask with all nine digits.
let allDigits = 0x1ff

/// Row, column and box of each of the 81 cells.
public let rowOf: [Int] = (0..<81).map { $0 / 9 }
public let colOf: [Int] = (0..<81).map { $0 % 9 }
public let boxOf: [Int] = (0..<81).map { ($0 / 9 / 3) * 3 + ($0 % 9) / 3 }

/// The 27 units: rows 0-8, columns 9-17, boxes 18-26, each listing its cells in order.
public let units: [[Int]] = {
    var out: [[Int]] = []
    for r in 0..<9 { out.append((0..<9).map { r * 9 + $0 }) }
    for c in 0..<9 { out.append((0..<9).map { $0 * 9 + c }) }
    for b in 0..<9 {
        let r0 = (b / 3) * 3
        let c0 = (b % 3) * 3
        out.append((0..<9).map { (r0 + $0 / 3) * 9 + c0 + $0 % 3 })
    }
    return out
}()

/// The 20 peers of each cell, in the order engine.js builds them (row, then column, then box).
public let peers: [[Int]] = (0..<81).map { i in
    var list: [Int] = []
    for u in [units[rowOf[i]], units[9 + colOf[i]], units[18 + boxOf[i]]] {
        for j in u where j != i && !list.contains(j) { list.append(j) }
    }
    return list
}

/// Bit for digit d (1...9).
@inline(__always) public func bit(_ d: Int) -> Int { 1 << (d - 1) }

@inline(__always) func popcount(_ m: Int) -> Int { m.nonzeroBitCount }

/// Lowest digit in a mask (1-based), as engine.js's lowDigit.
@inline(__always) func lowDigit(_ m: Int) -> Int { m.trailingZeroBitCount + 1 }

/// Digits in a mask, ascending.
func digitsOf(_ m: Int) -> [Int] { (1...9).filter { m & bit($0) != 0 } }

/// Every empty cell's possible digits as a mask (0 for filled cells).
public func candidatesOf(_ grid: [Int]) -> [Int] {
    var c = [Int](repeating: 0, count: 81)
    for i in 0..<81 where grid[i] == 0 {
        var m = allDigits
        for p in peers[i] where grid[p] != 0 { m &= ~bit(grid[p]) }
        c[i] = m
    }
    return c
}

/// Same as candidatesOf; the name the web game uses for the player's pencil marks.
public func pencilMarks(_ grid: [Int]) -> [Int] { candidatesOf(grid) }
