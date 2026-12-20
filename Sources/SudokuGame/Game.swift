// Game.swift
// One game in progress and its rules: placing, notes, erase, undo, mistakes, scoring, win and
// loss. Port of the game logic in sudoku-game js/game.js (newGame, place, toggleNote, erase,
// undo, win, lose, second chance, rewarded videos, relaxed games). The type encodes to the same
// JSON as the web game's `sudoku:game` key, so saved games move between the web, Android and iOS.

import SudokuEngine

public enum GameRules {
    public static let maxMistakes = 3
    public static let hintsPerGame = 3
    /// Extra hints a game can earn with rewarded videos once the free ones are used (game.js
    /// AD_HINTS_PER_GAME).
    public static let adHintsPerGame = 3
    public static let historyLimit = 300

    /// A finish under this many seconds earns a time bonus (game.js PAR_TIME).
    public static func parTime(_ level: Level) -> Int {
        switch level {
        case .easy: 480
        case .medium: 720
        case .hard: 1080
        case .expert: 1500
        case .master: 2100
        case .extreme: 2700
        }
    }
}

public enum GameMode: String, Codable, Sendable {
    case classic, daily
}

/// One cell before a move, for undo: index, value, notes bitmask.
public struct CellSnapshot: Codable, Equatable, Sendable {
    public var i: Int
    public var v: Int
    public var n: Int
}

/// One undoable move: the cells it changed, as they were before. A move that scored also keeps
/// its points and the cells it marked scored, so undo takes exactly those back. Encodes like the
/// web game's history entries: a plain list [{i,v,n}] for a move that scored nothing, and
/// {c: list, pts, sc: [cells]} for one that scored (older saves only have plain lists).
public struct Move: Codable, Equatable, Sendable {
    public var c: [CellSnapshot]
    public var pts: Int
    public var sc: [Int]

    public init(_ c: [CellSnapshot], pts: Int = 0, sc: [Int] = []) {
        self.c = c
        self.pts = pts
        self.sc = sc
    }

    private enum CodingKeys: String, CodingKey { case c, pts, sc }

    public init(from decoder: Decoder) throws {
        if let list = try? decoder.singleValueContainer().decode([CellSnapshot].self) {
            self.init(list)
            return
        }
        let k = try decoder.container(keyedBy: CodingKeys.self)
        self.init(try k.decode([CellSnapshot].self, forKey: .c),
                  pts: try k.decodeIfPresent(Int.self, forKey: .pts) ?? 0,
                  sc: try k.decodeIfPresent([Int].self, forKey: .sc) ?? [])
    }

    public func encode(to encoder: Encoder) throws {
        if pts == 0 && sc.isEmpty {
            var one = encoder.singleValueContainer()
            try one.encode(c)
        } else {
            var k = encoder.container(keyedBy: CodingKeys.self)
            try k.encode(c, forKey: .c)
            try k.encode(pts, forKey: .pts)
            try k.encode(sc, forKey: .sc)
        }
    }
}

/// What a placement did, so the UI can animate, play a sound and give haptics.
public enum PlaceOutcome: Equatable, Sendable {
    /// Nothing changed: a given, the same number again, or the game is over or paused.
    case ignored
    /// A wrong number (auto check on). `lost` when it was the last allowed mistake.
    case wrong(lost: Bool)
    /// The number went in. `units` are the rows (0-8), columns (9-17) and boxes (18-26) it
    /// completed; `solved` when it was the last one.
    case placed(gained: Int, units: [Int], solved: Bool)
}

/// The points a finished game adds at the end.
public struct WinBonus: Equatable, Sendable {
    public var time: Int
    public var perfect: Int
}

public struct Game: Codable, Equatable, Sendable {
    public var mode: GameMode
    /// The daily's date (YYYY-MM-DD), nil for classic games.
    public var date: String?
    public var level: Level
    public var seed: UInt32
    public var puzzle: [Int]
    public var solution: [Int]
    public var values: [Int]
    /// Pencil marks per cell, bit d-1 for digit d.
    public var notes: [Int]
    /// 1 where the cell has already scored (or was hinted), so it never scores twice.
    public var scored: [Int]
    public var history: [Move]
    public var mistakes: Int
    public var hints: Int
    /// Hints earned with a rewarded video in this game. Not in older saves (0).
    public var adHints: Int
    /// Continues after the third mistake earned with a rewarded video. Not in older saves (0).
    public var adContinues: Int
    /// Seconds played.
    public var time: Int
    public var score: Int
    /// The second chance after a loss has been used.
    public var second: Bool
    /// Played at some point with Show mistakes or Mistake limit off (game.js isRelaxed). Sticky:
    /// it stays set for the rest of the game. Relaxed games count in the stats on the device but
    /// not for the Game Center leaderboards and skill achievements. Not in older saves (false).
    public var relaxed: Bool
    public var paused: Bool
    public var lost: Bool
    public var won: Bool

    public init(_ p: Puzzle, mode: GameMode = .classic, date: String? = nil, relaxed: Bool = false) {
        self.mode = mode
        self.date = date
        level = p.level
        seed = p.seed
        puzzle = p.puzzle
        solution = p.solution
        values = p.puzzle
        notes = Array(repeating: 0, count: 81)
        scored = Array(repeating: 0, count: 81)
        history = []
        mistakes = 0
        hints = GameRules.hintsPerGame
        adHints = 0
        adContinues = 0
        time = 0
        score = 0
        second = false
        self.relaxed = relaxed
        paused = false
        lost = false
        won = false
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decode(GameMode.self, forKey: .mode)
        date = try c.decodeIfPresent(String.self, forKey: .date)
        level = try c.decode(Level.self, forKey: .level)
        seed = try c.decode(UInt32.self, forKey: .seed)
        puzzle = try c.decode([Int].self, forKey: .puzzle)
        solution = try c.decode([Int].self, forKey: .solution)
        values = try c.decode([Int].self, forKey: .values)
        notes = try c.decode([Int].self, forKey: .notes)
        scored = try c.decode([Int].self, forKey: .scored)
        history = try c.decode([Move].self, forKey: .history)
        mistakes = try c.decode(Int.self, forKey: .mistakes)
        hints = try c.decode(Int.self, forKey: .hints)
        adHints = try c.decodeIfPresent(Int.self, forKey: .adHints) ?? 0
        adContinues = try c.decodeIfPresent(Int.self, forKey: .adContinues) ?? 0
        time = try c.decode(Int.self, forKey: .time)
        score = try c.decode(Int.self, forKey: .score)
        second = try c.decode(Bool.self, forKey: .second)
        relaxed = try c.decodeIfPresent(Bool.self, forKey: .relaxed) ?? false
        paused = try c.decode(Bool.self, forKey: .paused)
        lost = try c.decode(Bool.self, forKey: .lost)
        won = try c.decode(Bool.self, forKey: .won)
    }

    /// A new classic game. `relaxed` when it starts with Show mistakes or Mistake limit off.
    public static func new(_ level: Level, seed: UInt32 = UInt32.random(in: .min ... .max), relaxed: Bool = false) -> Game {
        Game(generate(level, seed: seed), relaxed: relaxed)
    }

    /// The daily for a date, or nil before the first daily.
    public static func daily(_ dateKey: String, relaxed: Bool = false) -> Game? {
        Daily.puzzle(for: dateKey).map { Game($0, mode: .daily, date: dateKey, relaxed: relaxed) }
    }

    /// The settings the game is played with, now: Show mistakes or Mistake limit off makes it
    /// relaxed for good (game.js, the settings toggles). A won game stays as it was. True when
    /// this just made it relaxed, so the caller saves it.
    @discardableResult
    public mutating func note(_ settings: GameSettings) -> Bool {
        guard !won, !relaxed, settings.isRelaxed else { return false }
        relaxed = true
        return true
    }

    // MARK: State

    public var isOver: Bool { won || lost }
    /// Something can be typed: not over and not paused.
    public var isActive: Bool { !won && !lost && !paused }
    /// The player has done something and the game isn't finished: starting another loses it.
    public var isInProgress: Bool { !isOver && (values != puzzle || notes.contains { $0 != 0 } || time > 0) }
    public var isSolved: Bool { values == solution }
    public var filled: Int { values.filter { $0 != 0 }.count }
    public var empty: Int { 81 - filled }

    public func isGiven(_ i: Int) -> Bool { puzzle[i] != 0 }
    public func isWrong(_ i: Int) -> Bool { values[i] != 0 && values[i] != solution[i] }
    public func hasNote(_ i: Int, _ d: Int) -> Bool { notes[i] & bit(d) != 0 }

    /// A cell that can't change: a given, or a correct number when auto check is on.
    public func isLocked(_ i: Int, autoCheck: Bool) -> Bool {
        isGiven(i) || (autoCheck && values[i] != 0 && values[i] == solution[i])
    }

    /// Correct copies of a digit still to place.
    public func remaining(_ d: Int) -> Int {
        9 - (0..<81).filter { values[$0] == d && solution[$0] == d }.count
    }

    /// The correct numbers on the board (wrong ones count as empty).
    public var known: [Int] { (0..<81).map { values[$0] == solution[$0] ? values[$0] : 0 } }

    /// Units (rows 0-8, columns 9-17, boxes 18-26) through cell i that are complete and correct.
    public func completedUnits(_ i: Int) -> [Int] {
        [rowOf[i], 9 + colOf[i], 18 + boxOf[i]].filter { u in
            units[u].allSatisfy { values[$0] == solution[$0] }
        }
    }

    // MARK: Moves

    private mutating func push(_ changes: [CellSnapshot]) {
        guard !changes.isEmpty else { return }
        history.append(Move(changes))
        if history.count > GameRules.historyLimit { history.removeFirst() }
    }

    private func snap(_ i: Int) -> CellSnapshot { CellSnapshot(i: i, v: values[i], n: notes[i]) }

    private mutating func clearNotes(around i: Int, digit d: Int, into changes: inout [CellSnapshot]) {
        let b = bit(d)
        for p in peers[i] where notes[p] & b != 0 {
            if !changes.contains(where: { $0.i == p }) { changes.append(snap(p)) }
            notes[p] &= ~b
        }
    }

    /// Toggles a pencil mark. False when the cell has a number.
    @discardableResult
    public mutating func toggleNote(_ i: Int, _ d: Int) -> Bool {
        guard isActive, values[i] == 0 else { return false }
        let change = snap(i)
        notes[i] ^= bit(d)
        push([change])
        return true
    }

    /// Places a number. `fromHint` numbers never score.
    public mutating func place(_ i: Int, _ d: Int, settings: GameSettings, fromHint: Bool = false) -> PlaceOutcome {
        guard !won, !lost, fromHint || !paused else { return .ignored }
        guard !isLocked(i, autoCheck: settings.autoCheck) else { return .ignored }
        if values[i] == d && !fromHint { return .ignored }

        var changes = [snap(i)]
        values[i] = d
        notes[i] = 0
        let correct = d == solution[i]
        if settings.autoNotes && (correct || !settings.autoCheck) { clearNotes(around: i, digit: d, into: &changes) }
        push(changes)

        if !correct && settings.autoCheck {
            mistakes += 1
            let out = settings.mistakeLimit && mistakes >= GameRules.maxMistakes
            if out { lost = true }
            return .wrong(lost: out)
        }

        let base = level.config.base
        var gained = 0
        let newlyScored = correct && scored[i] == 0
        if newlyScored {
            scored[i] = 1
            if !fromHint { gained += base }
        }
        let done = correct ? completedUnits(i) : []
        if !done.isEmpty && !fromHint { gained += done.count * base * 2 }
        score += gained
        // remember what this move earned, so undoing it takes exactly that back
        if (newlyScored || gained > 0), !history.isEmpty {
            history[history.count - 1].pts = gained
            history[history.count - 1].sc = newlyScored ? [i] : []
        }
        return .placed(gained: gained, units: done, solved: isSolved)
    }

    /// Clears a cell's number and notes. False when there was nothing to clear.
    @discardableResult
    public mutating func erase(_ i: Int, settings: GameSettings) -> Bool {
        guard isActive, !isLocked(i, autoCheck: settings.autoCheck) else { return false }
        guard values[i] != 0 || notes[i] != 0 else { return false }
        let change = snap(i)
        values[i] = 0
        notes[i] = 0
        push([change])
        return true
    }

    /// Takes back the last move. Returns the cell it was about, or nil when there's nothing to undo.
    /// A move that scored gives its points back, and its cell can score again when refilled.
    /// Mistakes stay, as in the web game.
    @discardableResult
    public mutating func undo() -> Int? {
        guard isActive, let move = history.popLast(), let first = move.c.first else { return nil }
        for s in move.c {
            values[s.i] = s.v
            notes[s.i] = s.n
        }
        for j in move.sc { scored[j] = 0 }
        score = max(0, score - move.pts)
        return first.i
    }

    /// Fills every empty cell's pencil marks, as one undoable move.
    public mutating func fillNotes(_ marks: [Int]) {
        var changes: [CellSnapshot] = []
        for i in 0..<81 where values[i] == 0 && notes[i] != marks[i] {
            changes.append(snap(i))
            notes[i] = marks[i]
        }
        push(changes)
    }

    // MARK: End

    /// Adds the time and no-mistake bonuses and marks the game won. Call once, when `place`
    /// reports `solved`.
    public mutating func finishWin() -> WinBonus {
        won = true
        paused = false
        let base = level.config.base
        let par = Double(GameRules.parTime(level))
        let timeBonus = Int((Double(base * 30) * max(0, 1 - Double(time) / par)).rounded())
        let perfect = mistakes == 0 ? base * 10 : 0
        score += timeBonus + perfect
        return WinBonus(time: timeBonus, perfect: perfect)
    }

    /// The second chance after a loss: one more mistake allowed, once per game.
    public var canTakeSecondChance: Bool { lost && !second }

    // MARK: Rewarded videos

    /// The free hints are used up and a video can still earn one more (at most
    /// `GameRules.adHintsPerGame` a game). Also while paused: going to the background during the
    /// video pauses the game, and the reward still counts.
    public var canEarnAdHint: Bool { !isOver && hints <= 0 && adHints < GameRules.adHintsPerGame }

    /// Extra hints a video can still earn in this game.
    public var adHintsLeft: Int { max(0, GameRules.adHintsPerGame - adHints) }

    /// A video was watched for a hint: one more to spend.
    public mutating func earnAdHint() {
        guard canEarnAdHint else { return }
        adHints += 1
        hints += 1
    }

    /// A video was watched after the third mistake: the second chance, counted as a video continue.
    /// Doesn't make the game relaxed.
    public mutating func continueAfterAd() {
        guard canTakeSecondChance else { return }
        adContinues += 1
        takeSecondChance()
    }

    public mutating func takeSecondChance() {
        guard canTakeSecondChance else { return }
        second = true
        lost = false
        mistakes = GameRules.maxMistakes - 1
    }

    /// Starts the same puzzle again from the beginning. `relaxed` as for a new game: the settings
    /// it starts with.
    public mutating func restart(relaxed: Bool = false) {
        values = puzzle
        notes = Array(repeating: 0, count: 81)
        scored = Array(repeating: 0, count: 81)
        history = []
        mistakes = 0
        hints = GameRules.hintsPerGame
        adHints = 0
        adContinues = 0
        time = 0
        score = 0
        second = false
        self.relaxed = relaxed
        lost = false
        won = false
        paused = false
    }

    /// One second of play.
    public mutating func tick() {
        if isActive { time += 1 }
    }
}
