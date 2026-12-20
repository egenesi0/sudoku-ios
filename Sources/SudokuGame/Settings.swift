// Settings.swift
// The game settings, same keys and defaults as the web game's `sudoku:settings`
// (store.js DEFAULT_SETTINGS), plus haptics for iOS. Missing keys decode to the defaults.

public struct GameSettings: Codable, Equatable, Sendable {
    /// Wrong numbers turn red and count as mistakes.
    public var autoCheck = true
    /// Three mistakes end the game.
    public var mistakeLimit = true
    /// Tint the selected cell's row, column and box.
    public var highlightArea = true
    /// Tint the cells with the selected number.
    public var highlightSame = true
    /// Mark numbers that clash in a row, column or box.
    public var highlightDup = true
    /// Placing a number removes it from notes in its row, column and box.
    public var autoNotes = true
    public var timer = true
    public var sound = true
    public var haptics = true

    public init() {}

    /// Show mistakes or Mistake limit is off: a game played like this is relaxed (Game.relaxed).
    public var isRelaxed: Bool { !autoCheck || !mistakeLimit }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = GameSettings()
        autoCheck = try c.decodeIfPresent(Bool.self, forKey: .autoCheck) ?? d.autoCheck
        mistakeLimit = try c.decodeIfPresent(Bool.self, forKey: .mistakeLimit) ?? d.mistakeLimit
        highlightArea = try c.decodeIfPresent(Bool.self, forKey: .highlightArea) ?? d.highlightArea
        highlightSame = try c.decodeIfPresent(Bool.self, forKey: .highlightSame) ?? d.highlightSame
        highlightDup = try c.decodeIfPresent(Bool.self, forKey: .highlightDup) ?? d.highlightDup
        autoNotes = try c.decodeIfPresent(Bool.self, forKey: .autoNotes) ?? d.autoNotes
        timer = try c.decodeIfPresent(Bool.self, forKey: .timer) ?? d.timer
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? d.sound
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? d.haptics
    }
}
