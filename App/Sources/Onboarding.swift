import SwiftUI

/// How to play, in four pages, as on Android (sudoku-android native/ui.js "First open", from the
/// Figma file "Sudoku — Onboarding"). Each page has an eyebrow, a title with its key words in
/// accent, a line of text and a moving example: the board fills in, the rule's row and box light
/// up, a cell is picked and gets a 6 from the pad, and the three tools slide in. Each page plays
/// its motion when it comes on screen; Reduce Motion turns it into short fades.
/// Shown once on first launch and again from the Me tab. Asks for nothing.
struct OnboardingView: View {
    var onDone: () -> Void
    @State private var page = Launch.onboardingPage

    private static let last = 3

    var body: some View {
        VStack(spacing: 0) {
            topBar
            TabView(selection: $page) {
                ForEach(0...Self.last, id: \.self) { i in
                    OnboardingPage(index: i, active: page == i).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            footer
        }
        .background(Color.appBackground.ignoresSafeArea())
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
            }
            .buttonStyle(.glassProminent)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func go(_ to: Int) {
        guard (0...Self.last).contains(to), to != page else { return }
        withAnimation(.snappy) { page = to }
    }
}

// MARK: Pages

private struct OnboardingPage: View {
    var index: Int
    var active: Bool
    /// The page's motion: false while it is away (everything at its start), true once it is on screen.
    @State private var shown = false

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
        let page = Self.pages[index]
        GeometryReader { geo in
            // the board as large as fits under the text, never wider than the screen
            let side = max(160, min(geo.size.width - 48, 360, geo.size.height * (index == 2 ? 0.46 : 0.54)))
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Eyebrow("\(index + 1) / 4 · " + String(localized: page.eyebrow))
                        .padding(.top, 10)
                    Text(Self.accented(page.title))
                        .font(.syne(.extraBold, size: 32, relativeTo: .largeTitle))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 8)
                    Text(page.text)
                        .font(.body)
                        .foregroundStyle(Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                    art(side: side)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 22)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .onChange(of: active, initial: true) { _, on in
            if on {
                // a moment later, so the start state is on screen before the motion
                Task { @MainActor in shown = true }
            } else {
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) { shown = false }
            }
        }
    }

    @ViewBuilder
    private func art(side: CGFloat) -> some View {
        switch index {
        case 0: DemoBoard(kind: .fill, side: side, shown: shown)
        case 1: DemoBoard(kind: .rule, side: side, shown: shown)
        case 2:
            VStack(spacing: 14) {
                DemoBoard(kind: .play, side: side, shown: shown)
                DemoPad(width: side, shown: shown)
            }
        default: ToolCards(shown: shown)
        }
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

// MARK: The moving examples

/// The grid of the example (the Android walkthrough's): about three cells in four are given.
private enum Demo {
    static let solution: [[Int]] = ["534678912", "672195348", "198342567", "859761423", "426853791",
                                    "713924856", "961537284", "287419635", "345286179"]
        .map { $0.compactMap(\.wholeNumberValue) }

    static func given(_ r: Int, _ c: Int) -> Int { (c + 2 * r) % 4 != 0 ? solution[r][c] : 0 }

    /// The animation for a step that starts `delay` seconds after the page shows up.
    static func motion(_ delay: Double, duration: Double = 0.42, spring: Bool = false, reduced: Bool) -> Animation {
        if reduced { return .easeOut(duration: 0.15) }
        return (spring ? Animation.spring(duration: duration, bounce: 0.45) : .smooth(duration: duration)).delay(delay)
    }
}

/// A board like the play screen's: `fill` brings the numbers in box by box, `rule` lights up a
/// row and then a box, `play` picks a cell (its row and column tinted) and a 6 goes in.
private struct DemoBoard: View {
    enum Kind { case fill, rule, play }

    var kind: Kind
    var side: CGFloat
    var shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let row = 3, col = 4

    var body: some View {
        let cell = side / 9
        ZStack(alignment: .topLeading) {
            switch kind {
            case .fill: EmptyView()
            case .rule: ruleHighlights(cell)
            case .play: playHighlights(cell)
            }
            GridLines()
            digits(cell)
            if kind == .play { placed(cell) }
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
            if v != 0 && !(kind == .play && r == row && c == col) {
                let box = (r / 3) * 3 + c / 3, k = (r % 3) * 3 + c % 3
                let hidden = kind == .fill && !shown
                Text(verbatim: "\(v)")
                    .font(.syneFixed(.bold, size: cell * 0.5))
                    .foregroundStyle(Color.primary)
                    .frame(width: cell, height: cell)
                    .opacity(hidden ? 0 : 1)
                    .scaleEffect(hidden && !reduceMotion ? 0.8 : 1)
                    .animation(kind == .fill ? Demo.motion(0.3 + Double(box) * 0.11 + Double(k) * 0.03, reduced: reduceMotion) : nil,
                               value: shown)
                    .offset(x: CGFloat(c) * cell, y: CGFloat(r) * cell)
            }
        }
    }

    /// The row fills in left to right, then the box it shares with the left column settles in.
    private func ruleHighlights(_ cell: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<9, id: \.self) { c in
                Rectangle()
                    .fill(Color.accentSoft)
                    .frame(width: cell, height: cell)
                    .opacity(shown ? 1 : 0)
                    .animation(Demo.motion(0.3 + Double(c) * 0.12, duration: 0.45, reduced: reduceMotion), value: shown)
                    .offset(x: CGFloat(c) * cell, y: CGFloat(row) * cell)
            }
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.accentColor.opacity(0.14))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.accentColor, lineWidth: 2))
                .frame(width: cell * 3, height: cell * 3)
                .opacity(shown ? 1 : 0)
                .scaleEffect(shown || reduceMotion ? 1 : 1.06)
                .animation(Demo.motion(0.5, duration: 0.6, reduced: reduceMotion), value: shown)
                .offset(y: CGFloat(row) * cell)
        }
    }

    /// The selected cell's row and column, as on the play screen.
    private func playHighlights(_ cell: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<81, id: \.self) { i in
                let r = i / 9, c = i % 9
                if (r == row) != (c == col) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: cell, height: cell)
                        .offset(x: CGFloat(c) * cell, y: CGFloat(r) * cell)
                }
            }
            .opacity(shown ? 1 : 0)
            .animation(Demo.motion(0.2, duration: 0.35, reduced: reduceMotion), value: shown)
            Rectangle()
                .fill(Color.accentSoft.opacity(0.6))
                .frame(width: cell, height: cell)
                .opacity(shown ? 1 : 0)
                .animation(Demo.motion(0.45, duration: 0.3, reduced: reduceMotion), value: shown)
                .offset(x: CGFloat(col) * cell, y: CGFloat(row) * cell)
        }
    }

    /// The selection ring springs in, then the 6 from the pad lands.
    private func placed(_ cell: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.accentColor, lineWidth: 2.5)
                .frame(width: cell - 4, height: cell - 4)
                .opacity(shown ? 1 : 0)
                .scaleEffect(shown || reduceMotion ? 1 : 1.3)
                .animation(Demo.motion(0.55, duration: 0.5, spring: true, reduced: reduceMotion), value: shown)
                .offset(x: CGFloat(col) * cell + 2, y: CGFloat(row) * cell + 2)
            Text(verbatim: "6")
                .font(.syneFixed(.semiBold, size: cell * 0.5))
                .foregroundStyle(Color.accentColor)
                .frame(width: cell, height: cell)
                .opacity(shown ? 1 : 0)
                .scaleEffect(shown || reduceMotion ? 1 : 0.8)
                .animation(Demo.motion(1.0, duration: 0.35, spring: true, reduced: reduceMotion), value: shown)
                .offset(x: CGFloat(col) * cell, y: CGFloat(row) * cell)
        }
    }
}

/// The number pad under the play example: the 6 is pressed and gets a ring.
private struct DemoPad: View {
    var width: CGFloat
    var shown: Bool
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
                                .opacity(shown ? 1 : 0)
                                .scaleEffect(shown || reduceMotion ? 1 : 0.8)
                                .animation(Demo.motion(0.9, duration: 0.4, reduced: reduceMotion), value: shown)
                        }
                    }
                    .keyframeAnimator(initialValue: 1.0, trigger: d == 6 && !reduceMotion ? shown : false) { content, scale in
                        content.scaleEffect(scale)
                    } keyframes: { _ in
                        // the press: held until the ring shows, a quick dip, back
                        LinearKeyframe(1.0, duration: 0.9)
                        CubicKeyframe(0.9, duration: 0.14)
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
                .offset(y: shown || reduceMotion ? 0 : 14)
                .animation(Demo.motion(0.2 + Double(j) * 0.08, duration: 0.55, reduced: reduceMotion), value: shown)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
