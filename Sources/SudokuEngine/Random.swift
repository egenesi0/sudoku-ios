// Random.swift
// Seeded randomness, bit-for-bit identical to engine.js (hashSeed, mulberry32, shuffle),
// so a daily puzzle is the same for everyone on every platform.

/// engine.js hashSeed: a 32-bit hash of the string's UTF-16 code units (JavaScript's charCodeAt).
public func hashSeed(_ string: String) -> UInt32 {
    let codeUnits = Array(string.utf16)
    var h = UInt32(1779033703) ^ UInt32(truncatingIfNeeded: codeUnits.count)
    for u in codeUnits {
        h = (h ^ UInt32(u)) &* 3432918353
        h = (h << 13) | (h >> 19)
    }
    h = (h ^ (h >> 16)) &* 2246822507
    h = (h ^ (h >> 13)) &* 3266489909
    h ^= h >> 16
    return h
}

/// engine.js mulberry32: returns numbers in [0, 1), the same sequence as the web game for a seed.
public struct Mulberry32 {
    private var state: UInt32

    public init(seed: UInt32) { state = seed }

    public mutating func next() -> Double {
        state = state &+ 0x6d2b79f5
        var t = (state ^ (state >> 15)) &* (1 | state)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4294967296
    }
}

/// engine.js shuffle (Fisher-Yates from the end), in place.
func shuffle<T>(_ array: inout [T], _ rng: inout Mulberry32) {
    var i = array.count - 1
    while i > 0 {
        let j = Int((rng.next() * Double(i + 1)).rounded(.down))
        array.swapAt(i, j)
        i -= 1
    }
}
