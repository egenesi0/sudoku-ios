// GameTests.swift
// The game rules behave like game.js: scoring, mistakes, notes, undo, hints, win and loss.

import Foundation
import Testing
import SudokuEngine
@testable import SudokuGame

@Suite struct GameTests {
    let settings = GameSettings()

    func firstEmpty(_ g: Game) -> Int { (0..<81).first { g.values[$0] == 0 }! }
    func wrongDigit(_ g: Game, _ i: Int) -> Int { (1...9).first { $0 != g.solution[i] }! }

    @Test func newGameStartsClean() {
        let g = Game.new(.medium, seed: 7)
        #expect(g.values == g.puzzle)
        #expect(g.hints == 3 && g.mistakes == 0 && g.score == 0)
        #expect(!g.isInProgress)
    }

    @Test func correctNumberScoresOnce() {
        var g = Game.new(.easy, seed: 1)
        let i = firstEmpty(g)
        let out = g.place(i, g.solution[i], settings: settings)
        guard case .placed(let gained, _, false) = out else { Issue.record("\(out)"); return }
        #expect(gained >= 10 && g.score == gained)
        // locked once correct: can't be changed or erased
        let outcome = g.place(i, wrongDigit(g, i), settings: settings)

        #expect(outcome == .ignored)
        let erased = g.erase(i, settings: settings)
        #expect(!erased)
        #expect(g.isInProgress)
    }

    @Test func threeMistakesLose() {
        var g = Game.new(.easy, seed: 2)
        let i = firstEmpty(g)
        let outcome = g.place(i, wrongDigit(g, i), settings: settings)

        #expect(outcome == .wrong(lost: false))
        #expect(g.mistakes == 1 && g.isWrong(i))
        let others = (1...9).filter { $0 != g.solution[i] && $0 != g.values[i] }
        let second = g.place(i, others[0], settings: settings)

        #expect(second == .wrong(lost: false))
        let third = g.place(i, others[1], settings: settings)

        #expect(third == .wrong(lost: true))
        #expect(g.lost && g.isOver)
        #expect(g.canTakeSecondChance)
        g.takeSecondChance()
        #expect(!g.lost && g.mistakes == 2 && !g.canTakeSecondChance)
    }

    @Test func noLimitMeansNoLoss() {
        var s = settings
        s.mistakeLimit = false
        var g = Game.new(.easy, seed: 2)
        let i = firstEmpty(g)
        for d in (1...9).filter({ $0 != g.solution[i] }) { _ = g.place(i, d, settings: s) }
        #expect(g.mistakes == 8 && !g.lost)
    }

    @Test func notesAndAutoNotes() {
        var g = Game.new(.easy, seed: 3)
        let i = firstEmpty(g)
        let d = g.solution[i]
        let peer = peers[i].first { g.values[$0] == 0 }!
        let toggled = g.toggleNote(peer, d)
        #expect(toggled)
        #expect(g.hasNote(peer, d))
        _ = g.place(i, d, settings: settings)
        #expect(!g.hasNote(peer, d))
        // one undo brings back both the number and the peer's note
        let undone = g.undo()
        #expect(undone == i)
        #expect(g.values[i] == 0 && g.hasNote(peer, d))
    }

    @Test func undoKeepsPointsAndMistakes() {
        var g = Game.new(.easy, seed: 4)
        let i = firstEmpty(g)
        _ = g.place(i, wrongDigit(g, i), settings: settings)
        g.undo()
        #expect(g.values[i] == 0 && g.mistakes == 1)
    }

    @Test func undoTakesBackThePointsOfACorrectNumber() {
        var g = Game.new(.easy, seed: 4)
        let i = firstEmpty(g)
        _ = g.place(i, g.solution[i], settings: settings)
        #expect(g.score > 0 && g.scored[i] == 1)
        g.undo()
        #expect(g.values[i] == 0 && g.score == 0 && g.scored[i] == 0)
        // placing it again earns the points again
        guard case .placed(let gained, _, _) = g.place(i, g.solution[i], settings: settings) else {
            Issue.record("not placed"); return
        }
        #expect(gained > 0 && g.score == gained)
    }

    @Test func solvingWinsWithBonuses() {
        var g = Game.new(.easy, seed: 5)
        g.time = 240 // half of par
        var last = PlaceOutcome.ignored
        for i in 0..<81 where g.values[i] == 0 { last = g.place(i, g.solution[i], settings: settings) }
        guard case .placed(_, let units, true) = last else { Issue.record("\(last)"); return }
        #expect(units.count >= 1)
        let before = g.score
        let bonus = g.finishWin()
        #expect(bonus.time == 150) // 10 * 30 * 0.5
        #expect(bonus.perfect == 100)
        #expect(g.score == before + 250 && g.won)

        var r = Records()
        r.started(.easy)
        let w = r.won(g, bonus: bonus, today: "2026-12-16")
        #expect(r[.easy].won == 1 && r[.easy].bestTime == 240 && r[.easy].streak == 1)
        #expect(!w.record) // the first win isn't announced as a record
        #expect(r.history.last?.r == .won)
    }

    @Test func hintsPointAtWrongNumbersFirst() {
        var g = Game.new(.medium, seed: 6)
        let i = firstEmpty(g)
        _ = g.place(i, wrongDigit(g, i), settings: settings)
        let h = g.findHint(selected: -1)
        #expect(h.kind == .wrong && h.cell == i && h.digit == g.solution[i])
        g.spend(h)
        let out = g.apply(h, settings: settings)
        guard case .placed(0, _, _) = out else { Issue.record("\(out)"); return }
        #expect(g.values[i] == g.solution[i] && g.hints == 2)
    }

    @Test func hintsFindALogicalStep() {
        let g = Game.new(.easy, seed: 8)
        let h = g.findHint(selected: -1)
        #expect(h.cell >= 0 && h.digit == g.solution[h.cell])
        #expect([.naked, .hiddenRow, .hiddenCol, .hiddenBox].contains(h.kind))
    }

    @Test func savedGameRoundTripsAsWebJSON() throws {
        var g = Game.new(.hard, seed: 9)
        let i = firstEmpty(g)
        _ = g.place(i, g.solution[i], settings: settings)
        let data = try JSONEncoder().encode(g)
        let obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        #expect(obj["level"] as? String == "hard")
        #expect(obj["mode"] as? String == "classic")
        // a move that scored is saved as the web game's {c, pts, sc}
        let move = (obj["history"] as? [[String: Any]])?.first
        #expect((move?["c"] as? [[String: Int]])?.first?["i"] == i)
        #expect(move?["sc"] as? [Int] == [i])
        #expect((move?["pts"] as? Int ?? 0) > 0)
        #expect(try JSONDecoder().decode(Game.self, from: data) == g)
    }

    @Test func historyReadsPlainListsAndScoredMoves() throws {
        let json = #"[[{"i":3,"v":0,"n":4}],{"c":[{"i":5,"v":0,"n":0}],"pts":30,"sc":[5]}]"#
        let moves = try JSONDecoder().decode([Move].self, from: Data(json.utf8))
        #expect(moves == [Move([CellSnapshot(i: 3, v: 0, n: 4)]), Move([CellSnapshot(i: 5, v: 0, n: 0)], pts: 30, sc: [5])])
        let again = try JSONDecoder().decode([Move].self, from: try JSONEncoder().encode(moves))
        #expect(again == moves)
        let plain = try JSONSerialization.jsonObject(with: JSONEncoder().encode(moves[0]))
        #expect(plain is [Any])
    }

    @Test func settingsFillMissingKeys() throws {
        let s = try JSONDecoder().decode(GameSettings.self, from: Data(#"{"timer":false}"#.utf8))
        #expect(!s.timer && s.autoCheck && s.haptics)
    }

    @Test func dailyGame() {
        let g = Game.daily("2026-12-16")!
        #expect(g.mode == .daily && g.date == "2026-12-16" && g.level == .hard)
    }
}
