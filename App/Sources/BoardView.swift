import SwiftUI
import SudokuEngine
import SudokuGame

/// The 9×9 board. Tap a cell to select it. Highlights the selected cell's row, column and box,
/// cells with the same number, clashing numbers and, during a hint, its explanation in gold.
struct BoardView: View {
    var session: PlaySession

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / 9
            ZStack(alignment: .topLeading) {
                ForEach(0..<81, id: \.self) { i in
                    CellView(session: session, index: i, size: cell)
                        .frame(width: cell, height: cell)
                        .offset(x: CGFloat(colOf[i]) * cell, y: CGFloat(rowOf[i]) * cell)
                        .onTapGesture { session.tap(i) }
                }
                GridLines()
                    .allowsHitTesting(false)
                if let sel = session.selected {
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(Color.accentColor, lineWidth: 2.5)
                        .frame(width: cell - 4, height: cell - 4)
                        .offset(x: CGFloat(colOf[sel]) * cell + 2, y: CGFloat(rowOf[sel]) * cell + 2)
                        .allowsHitTesting(false)
                        .animation(.snappy(duration: 0.15), value: sel)
                }
                if let f = session.floatingScore {
                    FloatingScore(points: f.points)
                        .id(f.id)
                        .frame(width: cell, height: cell)
                        .offset(x: CGFloat(colOf[f.cell]) * cell, y: CGFloat(rowOf[f.cell]) * cell)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: side, height: side)
            .background(Color.card)
            .clipShape(.rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.line, lineWidth: 1.5))
            .blur(radius: session.game.paused ? 14 : 0)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Board")
    }
}

private struct CellView: View {
    var session: PlaySession
    var index: Int
    var size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 1

    private var game: Game { session.game }

    var body: some View {
        let v = game.values[index]
        ZStack {
            Rectangle().fill(background)
            if v != 0 {
                Text("\(v)")
                    .font(.syneFixed(game.isGiven(index) ? .bold : .semiBold, size: size * 0.5))
                    .foregroundStyle(foreground)
            } else if notes != 0 {
                NotesView(mask: notes, size: size, highlight: highlightDigit, gold: session.hintAnswer(index),
                          struck: struckNotes, strikes: index == session.hintPlay.target ? session.hintPlay.strikes : [:],
                          playID: session.hintPlay.id)
            }
        }
        .modifier(HintEffect(play: session.hintPlay, index: index, reduceMotion: reduceMotion))
        .scaleEffect(scale)
        .contentShape(.rect)
        .onChange(of: session.pulse.id) { _, _ in
            guard !reduceMotion, session.pulse.cells.contains(index) else { return }
            let up: CGFloat = session.pulse.kind == .wrong ? 0.9 : 1.12
            withAnimation(.snappy(duration: 0.12)) { scale = up } completion: {
                withAnimation(.spring(duration: 0.3, bounce: 0.5)) { scale = 1 }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Row \(rowOf[index] + 1), column \(colOf[index] + 1)")
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(session.selected == index ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { session.tap(index) }
    }

    /// While a hint is explained, the target (and the cells of a hidden single's unit that lost
    /// the digit) show what the solver knew; see `PlaySession.hintNotes`.
    private var notes: Int {
        let h = session.hintNotes(index)
        return h != 0 ? h : game.notes[index]
    }

    /// Notes ruled out by the hint: shown, but struck through.
    private var struckNotes: Int {
        guard session.hintNotes(index) != 0 else { return 0 }
        return notes & ~session.hintAnswer(index)
    }

    private var highlightDigit: Int {
        session.lockedDigit != 0 ? session.lockedDigit : session.selected.map { game.values[$0] } ?? 0
    }

    private var accessibilityValue: String {
        let v = game.values[index]
        if v == 0 { return game.notes[index] == 0 ? String(localized: "empty") : String(localized: "notes \((1...9).filter { game.hasNote(index, $0) }.map(String.init).joined(separator: " "))") }
        if game.isGiven(index) { return String(localized: "\(v), given") }
        return game.isWrong(index) && session.settings.autoCheck ? String(localized: "\(v), wrong") : "\(v)"
    }

    private var isHintBlocker: Bool { session.hint?.blockers.contains(index) ?? false }
    private var isHintRegion: Bool { session.hint?.region.contains(index) ?? false }

    private var background: Color {
        let s = session.settings
        if let h = session.hint, h.cell == index { return .goldSoft }
        if isHintBlocker { return .goldSoft.opacity(0.7) }
        if isHintRegion { return .primary.opacity(0.04) }
        let v = game.values[index]
        let digit = highlightDigit
        if digit != 0 && v == digit && (s.highlightSame || session.lockedDigit != 0) { return .accentSoft }
        // while a hint is up, its gold explanation is the only region highlight
        if session.hint == nil, let sel = session.selected, s.highlightArea, sel != index,
           rowOf[sel] == rowOf[index] || colOf[sel] == colOf[index] || boxOf[sel] == boxOf[index] {
            return .primary.opacity(0.05)
        }
        if session.selected == index { return .accentSoft.opacity(0.6) }
        return .clear
    }

    private var isClash: Bool {
        let v = game.values[index]
        guard v != 0, session.settings.highlightDup else { return false }
        return peers[index].contains { game.values[$0] == v }
    }

    private var foreground: Color {
        if isHintBlocker { return .gold }
        if session.settings.autoCheck && game.isWrong(index) { return .danger }
        if isClash && !game.isGiven(index) { return .danger }
        if game.isGiven(index) { return .primary }
        return .accentColor
    }
}

/// Pencil marks in a 3×3 grid. During a hint the ruled-out ones are struck through.
private struct NotesView: View {
    var mask: Int
    var size: CGFloat
    var highlight: Int
    /// Notes in gold: the hint's answer.
    var gold: Int = 0
    var struck: Int
    /// When each struck note falls away during the hint's explanation, by digit.
    var strikes: [Int: Double] = [:]
    var playID = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            ForEach(0..<3, id: \.self) { r in
                GridRow {
                    ForEach(1...3, id: \.self) { c in
                        let d = r * 3 + c
                        let isGold = gold & bit(d) != 0
                        let isStruck = struck & bit(d) != 0
                        Text(mask & bit(d) != 0 ? "\(d)" : " ")
                            .font(.system(size: size * (isGold ? 0.26 : 0.22), weight: isGold || d == highlight ? .bold : .medium).monospacedDigit())
                            .strikethrough(isStruck)
                            .foregroundStyle(isGold ? Color.gold : d == highlight ? Color.accentColor : Color.textSecondary)
                            .opacity(isStruck ? 0.45 : 1)
                            .frame(width: size / 3.4, height: size / 3.4)
                            .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? 0 : (strikes[d] != nil ? playID : 0)) { content, k in
                                content.scaleEffect(k)
                            } keyframes: { _ in
                                // note-out: held, then pops up and settles, struck
                                LinearKeyframe(1.0, duration: strikes[d] ?? 0)
                                LinearKeyframe(strikes[d] != nil ? 1.35 : 1, duration: 0.06)
                                SpringKeyframe(1.0, duration: 0.34)
                            }
                    }
                }
            }
        }
    }
}

/// The hint's explanation on one cell (game.js playHint and the hint-* keyframes in its CSS):
/// a gold sweep, a fade for a cell that lost the digit, a gold ring for a cell that decides it,
/// and a pulse on the target. Each waits for its turn in `PlaySession.HintPlay`.
private struct HintEffect: ViewModifier {
    var play: PlaySession.HintPlay
    var index: Int
    var reduceMotion: Bool

    struct FX {
        var glow = 0.0
        var dim = 1.0
        var ring = 0.0
        var scale = 1.0
    }

    func body(content: Content) -> some View {
        let sweep = play.sweep[index]
        let lost = play.lost[index]
        let reason = play.reasons[index]
        let isTarget = play.target == index
        let involved = sweep != nil || isTarget
        content.keyframeAnimator(initialValue: FX(), trigger: reduceMotion || !involved ? 0 : play.id) { view, fx in
            view
                .overlay(Rectangle().fill(Color.gold.opacity(0.35 * fx.glow)).allowsHitTesting(false))
                .overlay(
                    RoundedRectangle(cornerRadius: 6).strokeBorder(Color.gold, lineWidth: 2)
                        .padding(1).opacity(fx.ring).allowsHitTesting(false)
                )
                .opacity(fx.dim)
                .scaleEffect(fx.scale)
        } keyframes: { _ in
            // hint-sweep: 0.4 s, peak at 40%
            KeyframeTrack(\.glow) {
                LinearKeyframe(0, duration: sweep ?? 0)
                LinearKeyframe(sweep != nil ? 1 : 0, duration: 0.16)
                LinearKeyframe(0, duration: 0.24)
            }
            // hint-lost: 0.5 s, down to 0.4 at half way
            KeyframeTrack(\.dim) {
                LinearKeyframe(1, duration: lost ?? 0)
                LinearKeyframe(lost != nil ? 0.4 : 1, duration: 0.25)
                LinearKeyframe(1, duration: 0.25)
            }
            // hint-reason: 0.5 s, gold ring at half way
            KeyframeTrack(\.ring) {
                LinearKeyframe(0, duration: reason ?? 0)
                LinearKeyframe(reason != nil ? 1 : 0, duration: 0.25)
                LinearKeyframe(0, duration: 0.25)
            }
            // hint-reason scales to 1.04; the target's hl-pulse to 1.06 at 40% of 0.5 s
            KeyframeTrack(\.scale) {
                LinearKeyframe(1, duration: isTarget ? play.pulse : (reason ?? 0))
                LinearKeyframe(isTarget ? 1.06 : reason != nil ? 1.04 : 1, duration: isTarget ? 0.2 : 0.25)
                SpringKeyframe(1, duration: isTarget ? 0.3 : 0.25)
            }
        }
    }
}

private struct FloatingScore: View {
    var points: Int
    @State private var up = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text("+\(points)")
            .font(.syneFixed(.bold, size: 15))
            .foregroundStyle(Color.accentColor)
            .offset(y: up ? -34 : -6)
            .opacity(up ? 0 : 1)
            .onAppear {
                if reduceMotion { up = true; return }
                withAnimation(.easeOut(duration: 0.9)) { up = true }
            }
    }
}

private struct GridLines: View {
    var body: some View {
        Canvas { ctx, size in
            let c = size.width / 9
            for k in 1..<9 {
                var p = Path()
                p.move(to: CGPoint(x: CGFloat(k) * c, y: 0))
                p.addLine(to: CGPoint(x: CGFloat(k) * c, y: size.height))
                p.move(to: CGPoint(x: 0, y: CGFloat(k) * c))
                p.addLine(to: CGPoint(x: size.width, y: CGFloat(k) * c))
                let thick = k % 3 == 0
                ctx.stroke(p, with: .color(thick ? Color.primary.opacity(0.35) : Color.line), lineWidth: thick ? 1.6 : 0.8)
            }
        }
    }
}
