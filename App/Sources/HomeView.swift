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
        .background(.appBackground)
        .toolbar(.hidden, for: .navigationBar)
        // a one-screen layout: past this the cards can't fit their words
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onChange(of: router.pendingNew, initial: true) { _, level in
            guard let level else { return }
            router.pendingNew = nil
            confirmLevel = level
        }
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
            if app.isOpen(lv) {
                let best = app.records[lv].bestTime
                Button { start(lv) } label: {
                    Text(lv.title)
                    if best > 0 { Text("Best \(formatTime(best))") }
                }
            } else {
                LockedLevelItem(level: lv, records: app.records)
            }
        }
    }

    /// Continue (a compact pill, as on Android) with the round New game button beside it, or a
    /// New game pill when nothing is in progress.
    @ViewBuilder private var bottom: some View {
        if let g = app.resumable {
            HStack(spacing: 10) {
                Button { router.resume() } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Continue")
                                .font(.headline)
                            Text(continueMeta(g))
                                .font(.subheadline.monospacedDigit())
                                .opacity(0.65)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "play.fill")
                            .font(.body)
                    }
                    .foregroundStyle(.appBackground)
                    .padding(.leading, 24).padding(.trailing, 22)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(Color.primary, in: .capsule)
                    .contentShape(.capsule)
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Continue \(continueMeta(g))")

                Menu { levelMenu } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.medium))
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("New game")
            }
        } else {
            Menu { levelMenu } label: {
                HStack {
                    Text("New game").font(.headline)
                    Spacer()
                    Image(systemName: "plus").font(.title3.weight(.medium))
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity, minHeight: 64)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
        }
    }

    private func continueMeta(_ g: Game) -> String {
        g.mode == .daily
            ? String(localized: "Daily · \(g.level.title) · \(formatTime(g.time))")
            : "\(g.level.title) · \(formatTime(g.time))"
    }
}

/// A plain button that shrinks a little while pressed.
struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Today's daily: the small card in the middle of Home, as on Android (calendar tile with the
/// day, weekday and month, the title, the level and how far you are, Play or Continue).
/// The card opens the Daily tab; its button plays today's puzzle.
struct DailyCard: View {
    var app: AppModel
    var router: Router
    @State private var confirm = false

    var body: some View {
        let key = app.today
        let level = Daily.level(for: key) ?? .easy
        let solved = app.todaysDaily
        let current = app.game.flatMap { $0.mode == .daily && $0.date == key && !$0.isOver ? $0 : nil }
        VStack(spacing: 0) {
            CalendarTile(day: Calendar.gregorian.component(.day, from: .now))
            Text(Date.now.formatted(.dateTime.weekday(.wide)).uppercased() + " · " + Date.now.formatted(.gregorian.month(.wide)).uppercased())
                .font(.caption2.weight(.semibold)).tracking(1.4)
                .foregroundStyle(Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 12)
            Text("Daily challenge")
                .font(.syne(.bold, size: 20, relativeTo: .title3))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 6)
            HStack(spacing: 4) {
                if solved != nil {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                }
                Text(level.title).fontWeight(.semibold).foregroundStyle(Color.accentColor)
                Group {
                    if let solved {
                        Text("· \(formatTime(solved.time))")
                    } else if let current {
                        Text("· In progress · \(formatTime(current.time))")
                    } else {
                        Text("· Not played yet")
                    }
                }
                .foregroundStyle(Color.textSecondary)
            }
            .font(.footnote.monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.top, 8)
            if solved == nil {
                Button {
                    if app.wouldReplace(daily: true) { confirm = true } else { router.playDaily() }
                } label: {
                    Label(current != nil ? "Continue" : "Play", systemImage: "play.fill")
                        .labelStyle(DailyButtonLabel(icon: current == nil))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(Color.onAccent)
                        .background(Color.accentColor, in: .rect(cornerRadius: 14))
                }
                .buttonStyle(PressScale())
                .padding(.top, 16)
            }
        }
        .padding(.top, 20).padding(.horizontal, 14).padding(.bottom, solved == nil ? 14 : 20)
        .frame(maxWidth: 216)
        .background(Color.card, in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
        .contentShape(.rect(cornerRadius: 20))
        .onTapGesture { router.tab = .daily }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Open Daily") { router.tab = .daily }
        .confirmationDialog("Play today's daily?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Play daily", role: .destructive) { router.playDaily() }
        } message: {
            Text("Your current game will be lost.")
        }
    }
}

private struct DailyButtonLabel: LabelStyle {
    var icon: Bool
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            if icon { configuration.icon.imageScale(.small) }
            configuration.title
        }
    }
}

/// A calendar line icon with today's day in it, on a soft accent tile.
private struct CalendarTile: View {
    var day: Int

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16).fill(Color.accentSoft.opacity(0.55))
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 5).strokeBorder(lineWidth: 2)
                    Rectangle().frame(height: 2).padding(.top, 9)
                    HStack(spacing: 12) {
                        Capsule().frame(width: 2, height: 7)
                        Capsule().frame(width: 2, height: 7)
                    }
                    .offset(y: -3.5)
                    Text("\(day)")
                        .font(.syneFixed(.bold, size: 14))
                        .padding(.top, 13)
                }
                .frame(width: 34, height: 32)
            }
            .foregroundStyle(Color.accentColor)
        }
        .frame(width: 60, height: 60)
        .accessibilityHidden(true)
    }
}

/// The faded board behind Home, as on Android (native/ui.js "home-bg"): a large board with a
/// classic puzzle's givens, tilted 25° to the right and faded out in a circle.
private struct FadedBoard: View {
    private static let rows = ["530070000", "600195000", "098000060", "800060003", "400803001",
                               "700020006", "060000280", "000419005", "000080079"]
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width * 1.5
            Canvas { ctx, size in
                // drawn in the 360-point space of the Android SVG, scaled to fit
                let k = size.width / 364
                ctx.translateBy(x: 2 * k, y: 2 * k)
                ctx.scaleBy(x: k, y: k)
                for i in 1..<9 {
                    let v = CGFloat(i * 40)
                    var p = Path()
                    p.move(to: CGPoint(x: v, y: 0)); p.addLine(to: CGPoint(x: v, y: 360))
                    p.move(to: CGPoint(x: 0, y: v)); p.addLine(to: CGPoint(x: 360, y: v))
                    ctx.stroke(p, with: .color(.primary), lineWidth: i % 3 == 0 ? 1.6 : 0.8)
                }
                ctx.stroke(Path(roundedRect: CGRect(x: 0, y: 0, width: 360, height: 360), cornerRadius: 6),
                           with: .color(.primary), lineWidth: 2)
                for (r, row) in Self.rows.enumerated() {
                    for (c, ch) in row.enumerated() where ch != "0" {
                        let t = ctx.resolve(Text(String(ch)).font(.syneFixed(.bold, size: 19)).foregroundStyle(Color.primary))
                        ctx.draw(t, at: CGPoint(x: CGFloat(c * 40 + 20), y: CGFloat(r * 40 + 20)))
                    }
                }
            }
            .frame(width: side, height: side)
            .mask {
                RadialGradient(stops: [.init(color: .black, location: 0.35), .init(color: .clear, location: 1)],
                               center: .center, startRadius: 0, endRadius: side / 2)
            }
            .rotationEffect(.degrees(25))
            .opacity(scheme == .dark ? 0.07 : 0.09)
            .position(x: geo.size.width / 2, y: geo.size.height * 0.48)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
