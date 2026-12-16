import SwiftUI
import SudokuEngine
import SudokuGame

/// Home (Eli's 1.x layout): the title over a faded tilted board, today's daily, and at the
/// bottom Continue with a round New game button, or a New game button when nothing is in progress.
struct HomeView: View {
    var app: AppModel
    var router: Router
    @State private var confirmLevel: Level?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("Sudoku")
                Text(".").foregroundStyle(Color.accentColor)
            }
            .font(.syne(.extraBold, size: 64, relativeTo: .largeTitle))
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 8)

            Spacer()
            DailyCard(app: app, router: router)
                .frame(maxWidth: .infinity)
            Spacer()

            bottom
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .background {
            FadedBoard().ignoresSafeArea()
        }
        .background(Color.appBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        // a one-screen layout: past this the cards can't fit their words
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .confirmationDialog(
            "Start a new \(confirmLevel?.title ?? "") game?",
            isPresented: Binding(get: { confirmLevel != nil }, set: { if !$0 { confirmLevel = nil } }),
            titleVisibility: .visible, presenting: confirmLevel
        ) { level in
            Button("New game", role: .destructive) { router.newGame(level) }
        } message: { _ in
            Text("Your current game will be lost.")
        }
    }

    private func start(_ level: Level) {
        if app.wouldReplace() { confirmLevel = level } else { router.newGame(level) }
    }

    private var levelMenu: some View {
        ForEach(Level.allCases, id: \.self) { lv in
            let best = app.records[lv].bestTime
            Button { start(lv) } label: {
                Text(lv.title)
                if best > 0 { Text("Best \(formatTime(best))") }
            }
        }
    }

    @ViewBuilder private var bottom: some View {
        if let g = app.resumable {
            HStack(spacing: 12) {
                Button { router.resume() } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Eyebrow("Continue")
                            Text(g.mode == .daily ? "Daily" : g.level.title)
                                .font(.syne(.extraBold, size: 26, relativeTo: .title))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .foregroundStyle(Color.primary)
                            Text("\(g.mode == .daily ? g.level.title + " · " : "")\(formatTime(g.time)) · \(g.filled) of 81")
                                .font(.subheadline)
                                .foregroundStyle(Color.accentColor)
                        }
                        Spacer()
                        Image(systemName: "play.fill")
                            .font(.title2)
                            .foregroundStyle(Color.onAccent)
                            .frame(width: 72, height: 72)
                            .background(Color.accentColor, in: .circle)
                    }
                    .padding(.leading, 24).padding(.trailing, 14).padding(.vertical, 16)
                    .background(Color.accentSoft, in: .rect(cornerRadius: 30))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Continue \(g.mode == .daily ? "daily" : g.level.title), \(formatTime(g.time))")

                Menu { levelMenu } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.medium))
                        .frame(width: 64, height: 64)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("New game")
            }
        } else {
            Menu { levelMenu } label: {
                Label("New game", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.roundedRectangle(radius: 28))
        }
    }
}

/// Today's daily: a card in the middle of Home.
struct DailyCard: View {
    var app: AppModel
    var router: Router
    @State private var confirm = false

    var body: some View {
        let key = app.today
        let level = Daily.level(for: key) ?? .easy
        let solved = app.todaysDaily
        let current = app.game.flatMap { $0.mode == .daily && $0.date == key && !$0.isOver ? $0 : nil }
        VStack(spacing: 12) {
            Image(systemName: solved != nil ? "checkmark.seal.fill" : "calendar")
                .font(.system(size: 34))
                .foregroundStyle(Color.accentColor)
                .frame(width: 72, height: 72)
                .background(Color.accentSoft, in: .rect(cornerRadius: 20))
            Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()).uppercased())
                .font(.caption.weight(.semibold)).tracking(1.6)
                .foregroundStyle(Color.textSecondary)
            Text("Daily challenge").font(.syne(.bold, size: 24, relativeTo: .title2))
            Group {
                if let solved {
                    Text("\(level.title) · Solved in \(formatTime(solved.time))")
                } else if let current {
                    Text("\(level.title) · In progress · \(formatTime(current.time))")
                } else {
                    Text(level.title)
                }
            }
            .font(.subheadline)
            .foregroundStyle(Color.textSecondary)
            if solved == nil {
                Button {
                    if app.wouldReplace(daily: true) { confirm = true } else { router.playDaily() }
                } label: {
                    Text(current != nil ? "Continue" : "Play")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.glassProminent)
                .padding(.top, 4)
            }
        }
        .padding(22)
        .frame(maxWidth: 300)
        .background(Color.card, in: .rect(cornerRadius: 30))
        .shadow(color: .black.opacity(0.15), radius: 20, y: 10)
        .confirmationDialog("Play today's daily?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Play daily", role: .destructive) { router.playDaily() }
        } message: {
            Text("Your current game will be lost.")
        }
    }
}

/// The faded, tilted board behind Home.
private struct FadedBoard: View {
    private static let digits: [Int] = generate(.easy, seed: 2026).puzzle

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width * 1.25
            let c = side / 9
            Canvas { ctx, size in
                for k in 0...9 {
                    var p = Path()
                    p.move(to: CGPoint(x: CGFloat(k) * c, y: 0))
                    p.addLine(to: CGPoint(x: CGFloat(k) * c, y: side))
                    p.move(to: CGPoint(x: 0, y: CGFloat(k) * c))
                    p.addLine(to: CGPoint(x: side, y: CGFloat(k) * c))
                    ctx.stroke(p, with: .color(.primary), lineWidth: k % 3 == 0 ? 2 : 0.8)
                }
                for i in 0..<81 where Self.digits[i] != 0 && i % 3 == 0 {
                    let t = ctx.resolve(Text("\(Self.digits[i])").font(.syneFixed(.bold, size: c * 0.5)).foregroundStyle(Color.primary))
                    ctx.draw(t, at: CGPoint(x: (CGFloat(colOf[i]) + 0.5) * c, y: (CGFloat(rowOf[i]) + 0.5) * c))
                }
            }
            .frame(width: side, height: side)
            .rotationEffect(.degrees(-14))
            .position(x: geo.size.width / 2, y: geo.size.height * 0.5)
            .opacity(0.06)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
