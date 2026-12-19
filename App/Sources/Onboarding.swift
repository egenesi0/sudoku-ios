import SwiftUI

/// How to play, in four pages, as on Android (sudoku-android native/ui.js "First open", from the
/// Figma file "Sudoku — Onboarding"). Each page has an eyebrow, a title with its key words in
/// accent and a line of text, which slide in from the side the page comes from. Under them one
/// example board stays on screen for the first three pages and changes with them: its numbers fill
/// in, then a row and a box light up, then the number pad slides in under it, a cell is picked and
/// gets a 6. On the last page it steps aside for the three tools. Swipe or use the buttons to move;
/// Reduce Motion turns every move into a short fade.
/// Shown once on first launch and again from the Me tab. Asks for nothing.
struct OnboardingView: View {
    var onDone: () -> Void
    @State private var page = Launch.onboardingWalk ? 0 : Launch.onboardingPage
    /// The board's numbers are in (they fill in once, when How to play opens).
    @State private var filled = false
    /// The height of the tallest page's text, so the board doesn't move when the text changes.
    @State private var textHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let last = 3

    var body: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { geo in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        texts
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
                        stage(width: geo.size.width - 48,
                              height: max(230, geo.size.height - textHeight - 34))
                            .padding(.top, 22)
                            .padding(.bottom, 12)
                    }
                    .padding(.horizontal, 24)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
            }
            .contentShape(.rect)
            .simultaneousGesture(swipe)
            footer
        }
        .background(Color.appBackground.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: page)
        .onAppear {
            // a moment later, so the empty board is on screen before it fills in
            Task { @MainActor in filled = true }
            if Launch.onboardingWalk {
                Task { @MainActor in
                    while page < Launch.onboardingPage {
                        try? await Task.sleep(for: .seconds(0.7))
                        go(page + 1)
                    }
                }
            }
        }
    }

    /// Every page's text in one place, the current one shown: the tallest sets the height.
    private var texts: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0...Self.last, id: \.self) { i in
                PageText(index: i, page: page)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The board (pages 1 to 3), the number pad (page 3) and the tool cards (page 4), in one place
    /// so the board stays put while the pages change around it.
    private func stage(width: CGFloat, height: CGFloat) -> some View {
        let padGap: CGFloat = 14
        // as large as fits with the pad under it, so the board keeps its size and place on pages 1 to 3
        let side = max(160, min(width, 360, (height - padGap - 8) / 1.12))
        return ZStack(alignment: .top) {
            DemoBoard(page: page, filled: filled, side: side)
                .scaleEffect(page == 3 && !reduceMotion ? 0.9 : 1, anchor: .top)
                .opacity(page == 3 ? 0 : 1)
                .offset(x: page == 3 && !reduceMotion ? -side * 0.3 : 0)
                .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.5), value: page)
            DemoPad(width: side, active: page == 2)
                .opacity(page == 2 ? 1 : 0)
                .offset(y: side + padGap + (page == 2 || reduceMotion ? 0 : 20))
                .animation(Demo.step(page == 2, 0.1, duration: 0.5, reduced: reduceMotion), value: page)
            ToolCards(shown: page == 3)
        }
        .frame(maxWidth: .infinity, minHeight: height, alignment: .top)
    }

    /// A horizontal swipe anywhere on the page goes to the next or previous page.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { v in
                let dx = v.translation.width
                guard abs(dx) > 50, abs(dx) > abs(v.translation.height) * 1.5 else { return }
                go(page + (dx < 0 ? 1 : -1))
            }
    }

    /// Back (not on the first page) and Skip, which jumps to the last page (not on it).
    private var topBar: some View {
        HStack {
            Button("Back", systemImage: "chevron.left") { go(page - 1) }
                .labelStyle(.iconOnly)
                .frame(width: 30, height: 36)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .opacity(page == 0 ? 0 : 1)
                .disabled(page == 0)
            Spacer()
            Button("Skip") { go(Self.last) }
                .frame(minHeight: 36)
                .buttonStyle(.glass)
                .opacity(page == Self.last ? 0 : 1)
                .disabled(page == Self.last)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .animation(.snappy, value: page)
    }

    /// The page dots on the left, the main button on the right.
    private var footer: some View {
        HStack(spacing: 16) {
            HStack(spacing: 8) {
                ForEach(0...Self.last, id: \.self) { i in
                    Capsule()
                        .fill(i == page ? Color.accentColor : Color.line)
                        .frame(width: i == page ? 20 : 8, height: 8)
                }
            }
            .animation(.snappy, value: page)
            .accessibilityElement()
            .accessibilityLabel(Text("Page \(page + 1) of \(Self.last + 1)"))
            Spacer()
            Button {
                if page < Self.last { go(page + 1) } else { onDone() }
            } label: {
                Text(page < Self.last ? "Next" : "Start playing")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 50)
                    .contentTransition(.interpolate)
            }
            .buttonStyle(.glassProminent)
            .animation(.snappy, value: page == Self.last)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func go(_ to: Int) {
        guard (0...Self.last).contains(to), to != page else { return }
        page = to
    }
}

// MARK: Text

/// One page's eyebrow, title and text. The current page's slide in one after the other from the
/// side its page comes from; the others wait off to their side, hidden.
private struct PageText: View {
    var index: Int
    var page: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Content {
        var eyebrow: String.LocalizationValue
        var title: String.LocalizationValue
        var text: LocalizedStringKey
    }

    private static let pages: [Content] = [
        Content(eyebrow: "Welcome", title: "Fill the **grid.**",
                text: "Nine numbers in every row, column and box. Here is how a round works."),
        Content(eyebrow: "The rule", title: "Every row, column and **box.**",
                text: "Each one needs the numbers 1 to 9, once each. The highlighted row and box are the ones to check."),
        Content(eyebrow: "Playing", title: "Tap a cell, **then a number.**",
                text: "Select a cell, then pick a number from the pad. Hold a number to lock it."),
        Content(eyebrow: "Stuck?", title: "Use **hints.**",
                text: "A hint shows the next step and why. Notes let you pencil in candidates. Every puzzle has one solution."),
    ]

    var body: some View {
        let content = Self.pages[index]
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow("\(index + 1) / 4 · " + String(localized: content.eyebrow))
                .modifier(SlideIn(index: index, page: page, order: 0, reduced: reduceMotion))
                .padding(.top, 10)
            Text(Self.accented(content.title))
                .font(.syne(.extraBold, size: 32, relativeTo: .largeTitle))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .modifier(SlideIn(index: index, page: page, order: 1, reduced: reduceMotion))
                .padding(.top, 8)
            Text(content.text)
                .font(.body)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(SlideIn(index: index, page: page, order: 2, reduced: reduceMotion))
                .padding(.top, 10)
        }
        .accessibilityHidden(index != page)
    }

    /// The title with its **marked** words in accent (Markdown in the String Catalog).
    private static func accented(_ key: String.LocalizationValue) -> AttributedString {
        var a = AttributedString(localized: key)
        let marked = a.runs.filter { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true }.map(\.range)
        for r in marked {
            a[r].inlinePresentationIntent = nil
            a[r].foregroundColor = Color.accentColor
        }
        return a
    }
}

/// Fades a line in while it slides from its page's side; lines further down follow a beat later.
private struct SlideIn: ViewModifier {
    var index: Int
    var page: Int
    var order: Int
    var reduced: Bool

    func body(content: Content) -> some View {
        let here = index == page
        let side = CGFloat(max(-1, min(1, index - page)))
        content
            .opacity(here ? 1 : 0)
            .offset(x: reduced ? 0 : side * 44)
            .animation(reduced ? .easeOut(duration: 0.15)
                       : here ? .smooth(duration: 0.5).delay(0.04 + Double(order) * 0.06)
                       : .smooth(duration: 0.3),
                       value: page)
    }
}

// MARK: The moving example

/// The grid of the example (the Android walkthrough's): about three cells in four are given.
private enum Demo {
    static let solution: [[Int]] = ["534678912", "672195348", "198342567", "859761423", "426853791",
                                    "713924856", "961537284", "287419635", "345286179"]
        .map { $0.compactMap(\.wholeNumberValue) }

    static func given(_ r: Int, _ c: Int) -> Int { (c + 2 * r) % 4 != 0 ? solution[r][c] : 0 }

    /// The row and box of the rule page, and the empty cell of the play page, which is in both
    /// and takes a 6.
    static let row = 7, col = 6, boxRow = 6, boxCol = 6

    /// The animation of a step: on the way in it waits `delay` seconds after its page shows up,
    /// on the way out it just goes.
    static func step(_ on: Bool, _ delay: Double, duration: Double = 0.42, spring: Bool = false,
                     reduced: Bool) -> Animation {
        if reduced { return .easeOut(duration: 0.15) }
        if !on { return .smooth(duration: 0.25) }
        return (spring ? Animation.spring(duration: duration, bounce: 0.45) : .smooth(duration: duration)).delay(delay)
    }
}

/// A board like the play screen's, the same on the first three pages. Its numbers fill in box by
/// box when How to play opens; on the rule page a row lights up cell by cell, then a box settles
/// in; on the play page the selected cell's row and column are tinted, the selection ring springs
/// in, and a 6 from the pad lands in it.
private struct DemoBoard: View {
    var page: Int
    var filled: Bool
    var side: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let cell = side / 9
        ZStack(alignment: .topLeading) {
            ruleHighlights(cell, on: page == 1)
            playHighlights(cell, on: page == 2)
            GridLines()
            digits(cell)
            placed(cell, on: page == 2)
        }
        .frame(width: side, height: side)
        .background(Color.card)
        .clipShape(.rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.line, lineWidth: 1.5))
        .accessibilityHidden(true)
    }

    private func digits(_ cell: CGFloat) -> some View {
        ForEach(0..<81, id: \.self) { i in
            let r = i / 9, c = i % 9, v = Demo.given(r, c)
            if v != 0 {
                let box = (r / 3) * 3 + c / 3, k = (r % 3) * 3 + c % 3
                Text(verbatim: "\(v)")
                    .font(.syneFixed(.bold, size: cell * 0.5))
                    .foregroundStyle(Color.primary)
                    .frame(width: cell, height: cell)
                    .opacity(filled ? 1 : 0)
                    .scaleEffect(filled || reduceMotion ? 1 : 0.8)
                    .animation(Demo.step(filled, 0.3 + Double(box) * 0.11 + Double(k) * 0.03, reduced: reduceMotion),
                               value: filled)
                    .offset(x: CGFloat(c) * cell, y: CGFloat(r) * cell)
            }
        }
    }

    /// The row fills in left to right, then its box settles in around three of its cells.
    private func ruleHighlights(_ cell: CGFloat, on: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<9, id: \.self) { c in
                Rectangle()
                    .fill(Color.accentSoft)
                    .frame(width: cell, height: cell)
                    .opacity(on ? 1 : 0)
                    .animation(Demo.step(on, 0.25 + Double(c) * 0.08, duration: 0.4, reduced: reduceMotion), value: on)
                    .offset(x: CGFloat(c) * cell, y: CGFloat(Demo.row) * cell)
            }
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.accentColor.opacity(0.14))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.accentColor, lineWidth: 2))
                .frame(width: cell * 3, height: cell * 3)
                .opacity(on ? 1 : 0)
                .scaleEffect(on || reduceMotion ? 1 : 1.08)
                .animation(Demo.step(on, 0.85, duration: 0.55, spring: true, reduced: reduceMotion), value: on)
                .offset(x: CGFloat(Demo.boxCol) * cell, y: CGFloat(Demo.boxRow) * cell)
        }
        .frame(width: cell * 9, height: cell * 9, alignment: .topLeading)
    }

    /// The selected cell's row and column, and the cell itself, as on the play screen.
    private func playHighlights(_ cell: CGFloat, on: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<81, id: \.self) { i in
                let r = i / 9, c = i % 9
                if (r == Demo.row) != (c == Demo.col) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: cell, height: cell)
                        .offset(x: CGFloat(c) * cell, y: CGFloat(r) * cell)
                }
            }
            .opacity(on ? 1 : 0)
            .animation(Demo.step(on, 0.45, duration: 0.35, reduced: reduceMotion), value: on)
            Rectangle()
                .fill(Color.accentSoft.opacity(0.6))
                .frame(width: cell, height: cell)
                .opacity(on ? 1 : 0)
                .animation(Demo.step(on, 0.55, duration: 0.3, reduced: reduceMotion), value: on)
                .offset(x: CGFloat(Demo.col) * cell, y: CGFloat(Demo.row) * cell)
        }
        .frame(width: cell * 9, height: cell * 9, alignment: .topLeading)
    }

    /// The selection ring springs in, then the 6 from the pad lands.
    private func placed(_ cell: CGFloat, on: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.accentColor, lineWidth: 2.5)
                .frame(width: cell - 4, height: cell - 4)
                .opacity(on ? 1 : 0)
                .scaleEffect(on || reduceMotion ? 1 : 1.3)
                .animation(Demo.step(on, 0.6, duration: 0.5, spring: true, reduced: reduceMotion), value: on)
                .offset(x: CGFloat(Demo.col) * cell + 2, y: CGFloat(Demo.row) * cell + 2)
            Text(verbatim: "6")
                .font(.syneFixed(.semiBold, size: cell * 0.5))
                .foregroundStyle(Color.accentColor)
                .frame(width: cell, height: cell)
                .opacity(on ? 1 : 0)
                .scaleEffect(on || reduceMotion ? 1 : 0.6)
                .animation(Demo.step(on, 1.05, duration: 0.4, spring: true, reduced: reduceMotion), value: on)
                .offset(x: CGFloat(Demo.col) * cell, y: CGFloat(Demo.row) * cell)
        }
        .frame(width: cell * 9, height: cell * 9, alignment: .topLeading)
    }
}

/// The number pad under the board on the play page: the 6 is pressed and gets a ring.
private struct DemoPad: View {
    var width: CGFloat
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let key = (width - 8 * 4) / 9
        HStack(spacing: 4) {
            ForEach(1...9, id: \.self) { d in
                Text(verbatim: "\(d)")
                    .font(.syneFixed(.bold, size: min(22, key * 0.55)))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: key, height: key)
                    .background(Color.card, in: .rect(cornerRadius: 10))
                    .overlay {
                        if d == 6 {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(Color.accentColor, lineWidth: 2)
                                .padding(-3)
                                .opacity(active ? 1 : 0)
                                .scaleEffect(active || reduceMotion ? 1 : 0.8)
                                .animation(Demo.step(active, 0.85, duration: 0.4, reduced: reduceMotion), value: active)
                        }
                    }
                    .keyframeAnimator(initialValue: 1.0, trigger: d == 6 && !reduceMotion ? active : false) { content, scale in
                        content.scaleEffect(scale)
                    } keyframes: { _ in
                        // the press: held until the ring shows, a quick dip, back
                        LinearKeyframe(1.0, duration: 0.85)
                        CubicKeyframe(0.88, duration: 0.14)
                        SpringKeyframe(1.0, duration: 0.3)
                    }
            }
        }
        .frame(width: width)
        .accessibilityHidden(true)
    }
}

/// The last page: the three tools of the play screen, sliding in one after the other.
private struct ToolCards: View {
    var shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let items: [(icon: String, title: LocalizedStringKey, note: LocalizedStringKey)] = [
        ("lightbulb", "Hint", "Shows the next step, and the reason for it."),
        ("pencil", "Notes", "Pencil in candidates for each empty cell."),
        ("arrow.uturn.backward", "Undo", "Step back one move at a time."),
    ]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(items.indices, id: \.self) { j in
                let item = items[j]
                HStack(spacing: 14) {
                    IconTile(systemName: item.icon)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.body.weight(.semibold))
                        Text(item.note)
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(Color.card, in: .rect(cornerRadius: 18))
                .opacity(shown ? 1 : 0)
                .offset(x: shown || reduceMotion ? 0 : 48)
                .animation(Demo.step(shown, 0.15 + Double(j) * 0.08, duration: 0.55, reduced: reduceMotion), value: shown)
                .accessibilityElement(children: .combine)
                .accessibilityHidden(!shown)
            }
        }
        .allowsHitTesting(false)
    }
}
