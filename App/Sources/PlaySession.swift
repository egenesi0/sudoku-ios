import Foundation
import Observation
import SudokuEngine
import SudokuGame

/// The play screen's state around one `Game`: selection, notes mode, the locked number, the
/// hint being explained, the clock, and the end of the game. Every change is saved through
/// `AppModel`. Mirrors the input handling in game.js (input, place, erase, undo, hint, lock).
@MainActor
@Observable
final class PlaySession {
    let app: AppModel
    private(set) var game: Game
    var selected: Int?
    var notesMode = false
    /// Long-press a number to lock it: every empty cell tapped gets that number.
    private(set) var lockedDigit = 0
    /// The hint being explained on the board (gold) and in the sheet.
    private(set) var hint: Hint?
    var showHintSheet = false
    /// Set when the game is won, for the win screen.
    private(set) var win: WinSummary?
    /// The streak before a loss, for the game over screen.
    private(set) var lostStreak = 0
    var showOver = false
    /// A rewarded video is on screen (for a hint or to continue).
    private(set) var watching = false
    /// The last video couldn't be shown, so the screen can say so.
    private(set) var videoFailed = false
    /// Cells that just changed, for a short animation: (cell, kind, id).
    private(set) var pulse: (cells: [Int], kind: PulseKind, id: Int) = ([], .place, 0)
    /// The last points won, shown floating over the cell.
    private(set) var floatingScore: (cell: Int, points: Int, id: Int)?

    enum PulseKind { case place, wrong, wave, hint }

    /// The hint's explanation played on the board, as playHint in game.js: the target's row,
    /// column and box (a hidden single: its one unit) are swept in turn, the cells that lost the
    /// digit fade, the cells that decide it light up one at a time, the target's ruled-out notes
    /// fall away and the target pulses. Delays in seconds from the start; `id` restarts it.
    struct HintPlay: Equatable {
        var id = 0
        var sweep: [Int: Double] = [:]
        var lost: [Int: Double] = [:]
        var reasons: [Int: Double] = [:]
        /// Delay of each struck note of the target, by digit.
        var strikes: [Int: Double] = [:]
        var pulse: Double = 0
        var target = -1
    }
    private(set) var hintPlay = HintPlay()

    private var clock: Task<Void, Never>?
    private var visible = false

    init(app: AppModel, game: Game) {
        self.app = app
        self.game = game
        app.playing = self
        prepareVideo()
    }

    var settings: GameSettings { app.settings }

    // MARK: Clock

    /// The play screen is on screen and the app is active.
    func setVisible(_ v: Bool) {
        visible = v
        // a finished game was saved when it ended (and a lost one may be booked and gone by now)
        if v { startClock() } else { stopClock(); if !game.isOver { save() } }
    }

    private func startClock() {
        stopClock()
        guard visible, game.isActive else { return }
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.game.tick()
                if self.game.time % 5 == 0 { self.save() }
            }
        }
    }

    private func stopClock() {
        clock?.cancel()
        clock = nil
    }

    func setPaused(_ p: Bool) {
        guard !game.isOver else { return }
        game.paused = p
        save()
        p ? stopClock() : startClock()
    }

    private func save() {
        game.note(settings)
        app.update(game)
        prepareVideo()
    }

    /// This session plays the game the app has saved (and not one replaced by iCloud or a new game).
    func owns(_ saved: Game?) -> Bool {
        guard let saved else { return false }
        return saved.seed == game.seed && saved.level == game.level && saved.mode == game.mode && saved.date == game.date
    }

    /// The settings changed while this game is open: Show mistakes or Mistake limit off makes it
    /// relaxed.
    func noteSettings() {
        guard !game.isOver, game.note(settings) else { return }
        save()
    }

    // MARK: Input

    func tap(_ i: Int) {
        guard game.isActive else { return }
        if lockedDigit != 0 && game.values[i] == 0 {
            selected = i
            input(lockedDigit)
            return
        }
        if hint?.cell != i { hint = nil }
        selected = i
        Feedback.shared.play(.select)
    }

    /// A tap on a number.
    func digit(_ d: Int) {
        guard game.isActive else { return }
        if lockedDigit != 0 {
            setLock(lockedDigit == d ? 0 : d)
            return
        }
        input(d)
    }

    func longPress(_ d: Int) {
        guard game.isActive else { return }
        setLock(lockedDigit == d ? 0 : d)
    }

    private func setLock(_ d: Int) {
        // a finished number can't be locked
        let d = d != 0 && game.remaining(d) == 0 ? 0 : d
        if d != lockedDigit { selected = nil }
        lockedDigit = d
        if d != 0 { Feedback.shared.play(.select) }
    }

    private func input(_ d: Int) {
        guard let i = selected else {
            // no cell chosen: highlight that digit's cells
            if let first = game.values.firstIndex(of: d) { selected = first }
            return
        }
        if notesMode {
            if game.toggleNote(i, d) {
                hint = nil
                Feedback.shared.play(.note)
                save()
            }
        } else {
            place(i, d)
        }
    }

    private func place(_ i: Int, _ d: Int) {
        hint = nil
        handle(game.place(i, d, settings: settings), at: i, fromHint: false)
    }

    private func handle(_ outcome: PlaceOutcome, at i: Int, fromHint: Bool) {
        switch outcome {
        case .ignored:
            return
        case .wrong(let lost):
            Feedback.shared.play(.wrong)
            animate([i], .wrong)
            if lost { lose() }
        case .placed(let gained, let units, let solved):
            // With a locked number, let go of the cell once its number is in, and unlock the
            // number once all nine are placed. A cell selected by hand stays selected.
            if lockedDigit != 0 {
                if selected == i { selected = nil }
                if game.remaining(lockedDigit) == 0 { lockedDigit = 0 }
            }
            if gained > 0 { floatingScore = (i, gained, (floatingScore?.id ?? 0) + 1) }
            if solved {
                finishWin(last: i)
                return
            }
            if !units.isEmpty {
                Feedback.shared.play(.unit)
                animate(Array(Set(units.flatMap { SudokuEngine.units[$0] })), .wave)
            } else {
                Feedback.shared.play(fromHint ? .hint : .place)
                animate([i], fromHint ? .hint : .place)
            }
        }
        save()
    }

    private func animate(_ cells: [Int], _ kind: PulseKind) {
        pulse = (cells, kind, pulse.id + 1)
    }

    func erase() {
        guard let i = selected else { return }
        hint = nil
        if game.erase(i, settings: settings) {
            Feedback.shared.play(.tap)
            save()
        }
    }

    func undo() {
        hint = nil
        if let i = game.undo() {
            selected = i
            Feedback.shared.play(.tap)
            save()
        }
    }

    func toggleNotesMode() {
        notesMode.toggle()
        Feedback.shared.play(.select)
    }

    // MARK: Hints

    var hintsLeft: Int { game.hints }

    /// The hint button. A hint still on screen is shown again instead of spending another.
    func askHint() {
        guard game.isActive else { return }
        videoFailed = false
        if let h = hint, h.kind != .wrong, h.cell >= 0 || h.fill {
            showHintSheet = true
            replayHint(after: 0.35)
            return
        }
        guard game.hints > 0 else {
            hint = nil
            showHintSheet = true // the sheet says no hints are left, or offers a video for one more
            if game.canEarnAdHint { AdsManager.shared.prepare() }
            return
        }
        let h = game.findHint(selected: selected ?? -1)
        hint = h
        if game.costs(h) {
            game.spend(h)
            if h.cell >= 0 { selected = h.cell }
            Feedback.shared.play(.hint)
            save()
        }
        showHintSheet = true
        // the board explanation starts once the sheet is up
        replayHint(after: 0.35)
    }

    /// Plays the hint's explanation on the board again (the sheet's replay button).
    func replayHint(after lead: Double = 0) {
        guard let h = hint, h.cell >= 0, h.kind != .wrong, h.kind != .notes else { return }
        let sweepStep = 0.045, reasonStep = 0.17, noteStep = 0.09
        let cellUnits: [Int] = h.unit.map { [$0] } ?? [rowOf[h.cell], 9 + colOf[h.cell], 18 + boxOf[h.cell]]
        var play = HintPlay(id: hintPlay.id + 1, target: h.cell)
        var seen: Set<Int> = [h.cell]
        var lost: [Int] = [], reasons: [Int] = []
        var k = 0
        for u in cellUnits {
            for i in SudokuEngine.units[u] where !seen.contains(i) {
                seen.insert(i)
                play.sweep[i] = lead + Double(k) * sweepStep
                if h.region.contains(i) { lost.append(i) }
                if h.blockers.contains(i) { reasons.append(i) }
                k += 1
            }
        }
        var t = lead + Double(k) * sweepStep + 0.1
        for (n, i) in lost.enumerated() { play.lost[i] = t + Double(n) * reasonStep }
        t += Double(lost.count) * reasonStep
        for (n, i) in reasons.enumerated() { play.reasons[i] = t + Double(n) * reasonStep }
        t += Double(reasons.count) * reasonStep
        let struck = (1...9).filter { hintNotes(h.cell) & bit($0) != 0 && hintAnswer(h.cell) & bit($0) == 0 }
        for (n, d) in struck.enumerated() { play.strikes[d] = t + Double(n) * noteStep }
        t += Double(struck.count) * noteStep
        play.pulse = t
        hintPlay = play
    }

    /// During a hint, the notes a cell shows (game.js renderBoard): a naked single's target shows
    /// all nine, a hidden single's target only its digit, and an empty cell of the hidden
    /// single's unit that lost the digit shows just that digit, struck. 0 = the cell's own notes.
    func hintNotes(_ i: Int) -> Int {
        guard let h = hint, h.cell >= 0, h.kind != .wrong, h.kind != .notes, game.values[i] == 0 else { return 0 }
        if i == h.cell { return h.unit != nil ? bit(h.digit) : 0x1ff }
        if h.region.contains(i) { return bit(h.digit) }
        return 0
    }

    /// The notes shown in gold during a hint: the candidates the solver had for the target.
    func hintAnswer(_ i: Int) -> Int {
        guard let h = hint, i == h.cell, h.kind != .wrong, h.kind != .notes, h.marks.indices.contains(i) else { return 0 }
        return h.marks[i]
    }

    /// "Show cell": close the sheet and leave the explanation on the board.
    func showHintCell() {
        showHintSheet = false
        if let h = hint, h.cell >= 0 { selected = h.cell }
    }

    /// "Place n" / "Fill notes".
    func applyHint() {
        showHintSheet = false
        guard let h = hint else { return }
        hint = nil
        let outcome = game.apply(h, settings: settings)
        if h.kind == .notes {
            Feedback.shared.play(.note)
            save()
            return
        }
        selected = h.cell
        handle(outcome, at: h.cell, fromHint: true)
    }

    // MARK: Rewarded videos

    /// The hint sheet can offer a video for one more hint: the free hints are used up, the game
    /// hasn't had its three extra ones, and a video is loaded.
    var canOfferVideoHint: Bool { game.isActive && game.canEarnAdHint && AdsManager.shared.isReady }

    /// The game over screen can offer a video to carry on: the game hasn't had its one way back,
    /// and a video is loaded. With no video there's no button (no free continue).
    var canOfferVideoContinue: Bool { game.lost && game.canTakeSecondChance && AdsManager.shared.isReady }

    /// Loads a video once the game gets near needing one: the free hints are used up, or one more
    /// mistake would end it.
    private func prepareVideo() {
        let nearLoss = settings.autoCheck && settings.mistakeLimit && !game.second
            && game.mistakes >= GameRules.maxMistakes - 1
        if game.canEarnAdHint || (!game.won && nearLoss) { AdsManager.shared.prepare() }
    }

    /// "Watch video" in the hint sheet: on the reward, one more hint, shown as any other.
    func watchVideoForHint() {
        guard canOfferVideoHint, !watching else { return }
        watching = true
        videoFailed = false
        stopClock()
        Task {
            let watched = await AdsManager.shared.show(.hint)
            watching = false
            if watched && game.canEarnAdHint {
                game.earnAdHint()
                save()
            } else {
                videoFailed = !watched
            }
            resumeAfterVideo()
            if watched { askHint() }
        }
    }

    /// "Watch a video to continue" on the game over screen: on the reward, the second chance.
    func watchVideoToContinue() {
        guard canOfferVideoContinue, !watching else { return }
        watching = true
        videoFailed = false
        Task {
            let watched = await AdsManager.shared.show(.continue)
            watching = false
            guard watched, game.canTakeSecondChance else {
                videoFailed = !watched
                return
            }
            game.continueAfterAd()
            showOver = false
            save()
            resumeAfterVideo()
        }
    }

    /// Play carries on where it was after a video (going to the background meanwhile paused it).
    private func resumeAfterVideo() {
        if game.paused && !game.isOver {
            setPaused(false)
        } else {
            startClock()
        }
    }

    // MARK: End

    private func finishWin(last: Int) {
        stopClock()
        let bonus = game.finishWin()
        selected = nil
        lockedDigit = 0
        animate(Array(0..<81), .wave)
        Feedback.shared.play(.win)
        win = app.booked(win: game, bonus: bonus)
    }

    private func lose() {
        stopClock()
        lostStreak = app.records[game.level].streak
        lockedDigit = 0
        videoFailed = false
        Feedback.shared.play(.lose)
        save()
        if game.canTakeSecondChance { AdsManager.shared.prepare() }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            self?.showOver = true
        }
    }

    /// "Try again": the same puzzle from the start. The loss is booked first.
    func tryAgain() {
        app.bookLoss()
        game.restart(relaxed: settings.isRelaxed)
        app.noteStarted(game.level)
        resetUI()
        save()
        startClock()
    }

    func restart() {
        game.restart(relaxed: settings.isRelaxed)
        resetUI()
        save()
        startClock()
    }

    private func resetUI() {
        selected = nil
        notesMode = false
        lockedDigit = 0
        hint = nil
        win = nil
        showOver = false
        videoFailed = false
    }

    /// The game screen is left after a loss (Home or New game).
    func leaveLost() {
        if game.lost { app.bookLoss() }
    }

    // MARK: Screenshots (Launch)

    /// Fills `n` empty cells with their correct numbers, as a game in progress.
    func demoFill(_ n: Int) {
        var left = n
        for i in 0..<81 where left > 0 && game.values[i] == 0 {
            _ = game.place(i, game.solution[i], settings: settings)
            left -= 1
        }
        game.time = 60 * 4 + 21
        if let i = (0..<81).first(where: { game.values[$0] == 0 }) {
            _ = game.toggleNote(i, game.solution[i])
        }
        save()
    }

    /// Solves the puzzle, the last number through the normal input.
    func demoFinish() {
        let empty = (0..<81).filter { game.values[$0] == 0 }
        for i in empty.dropLast() { _ = game.place(i, game.solution[i], settings: settings) }
        game.time = 10 * 60 + 52
        guard let last = empty.last else { return }
        selected = last
        input(game.solution[last])
    }

    /// Makes three mistakes.
    func demoLose() {
        guard let i = (0..<81).first(where: { game.values[$0] == 0 }) else { return }
        game.time = 8 * 60 + 14
        for d in (1...9).filter({ $0 != game.solution[i] }).prefix(3) {
            selected = i
            input(d)
        }
    }
}
