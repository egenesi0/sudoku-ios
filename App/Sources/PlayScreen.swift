import SwiftUI
import SudokuEngine
import SudokuGame

extension Level {
    var title: String {
        switch self {
        case .easy: String(localized: "Easy")
        case .medium: String(localized: "Medium")
        case .hard: String(localized: "Hard")
        case .expert: String(localized: "Expert")
        case .master: String(localized: "Master")
        case .extreme: String(localized: "Extreme")
        }
    }
}

/// The play screen (mockup ios-2-play): level and points in the navigation bar with pause and a
/// menu, the mistakes and time chips, the board, the tool row and the number pad.
struct PlayScreen: View {
    @Bindable var session: PlaySession
    /// Leaves the play screen (back to Home).
    var onExit: () -> Void
    /// Starts a new game at a level and stays on the play screen.
    var onNewGame: (Level) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var askRestart = false

    private var game: Game { session.game }

    var body: some View {
        VStack(spacing: 14) {
            Chips(session: session)
            ZStack {
                BoardView(session: session)
                if game.paused { PausedOverlay { session.setPaused(false) } }
                if session.watching && !AdsManager.shared.isShowing { VideoLoading() }
            }
            ToolRow(session: session)
            NumberPad(session: session)
            LockCaption(digit: session.lockedDigit)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .background(.appBackground)
        .navigationTitle(game.mode == .daily ? String(localized: "Daily · \(game.level.title)") : game.level.title)
        .navigationSubtitle("\(formatNumber(game.score)) pts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    session.setPaused(!game.paused)
                } label: {
                    Label(game.paused ? "Resume" : "Pause", systemImage: game.paused ? "play.fill" : "pause.fill")
                }
                .disabled(game.isOver)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Restart this puzzle", systemImage: "arrow.counterclockwise") { askRestart = true }
                    if game.mode == .classic {
                        Menu("New game", systemImage: "plus") {
                            ForEach(Level.allCases, id: \.self) { lv in
                                if session.app.isOpen(lv) {
                                    Button(lv.title) { onNewGame(lv) }
                                } else {
                                    LockedLevelItem(level: lv, records: session.app.records)
                                }
                            }
                        }
                    }
                } label: {
                    Label("More", systemImage: "ellipsis")
                }
            }
        }
        .confirmationDialog("Restart this puzzle?", isPresented: $askRestart, titleVisibility: .visible) {
            Button("Restart", role: .destructive) { session.restart() }
        } message: {
            Text("Your numbers, notes and points on this puzzle will be cleared.")
        }
        .alert("Continue with a video?", isPresented: $session.askContinue) {
            Button("Yes") { session.watchVideoToContinue() }
                .keyboardShortcut(.defaultAction)
            Button("No", role: .cancel) { session.declineContinue() }
        } message: {
            Text("Watch a short video to take back your last mistake and keep playing.")
        }
        .alert("One more hint?", isPresented: $session.askVideoHint) {
            Button("Yes") { session.watchVideoForHint() }
                .keyboardShortcut(.defaultAction)
            Button("No", role: .cancel) {}
        } message: {
            Text("Watch a short video for one more hint? (\(game.adHintsLeft) left for this game)")
        }
        .sheet(isPresented: $session.showHintSheet) {
            HintSheet(session: session)
                .presentationDetents([.height(320)])
                .presentationBackgroundInteraction(.enabled(upThrough: .height(320)))
        }
        .fullScreenCover(isPresented: Binding(get: { session.win != nil }, set: { _ in })) {
            if let w = session.win {
                WinScreen(game: game, summary: w, onHome: onExit, onNewGame: {
                    game.mode == .daily ? onExit() : onNewGame(game.level)
                })
            }
        }
        .fullScreenCover(isPresented: $session.showOver) {
            GameOverScreen(game: game, streak: session.lostStreak, best: session.app.records[game.level].bestStreak,
                           onTryAgain: { session.tryAgain() },
                           onHome: { session.leaveLost(); onExit() },
                           onNewGame: { session.leaveLost(); game.mode == .daily ? onExit() : onNewGame(game.level) },
                           onWatchVideo: session.canOfferVideoContinue || session.watching ? { session.watchVideoToContinue() } : nil,
                           watching: session.watching,
                           videoFailed: session.videoFailed)
        }
        .onAppear { session.setVisible(scenePhase == .active) }
        .onDisappear { session.setVisible(false) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && !game.isOver { session.setPaused(true) }
            session.setVisible(phase == .active)
        }
    }
}

// MARK: Chips

private struct Chips: View {
    var session: PlaySession

    var body: some View {
        let g = session.game
        let s = session.settings
        HStack {
            if s.autoCheck {
                HStack(spacing: 8) {
                    Text("MISTAKES").font(.caption.weight(.semibold)).tracking(1.6)
                    Text(s.mistakeLimit ? "\(g.mistakes)/\(GameRules.maxMistakes)" : "\(g.mistakes)")
                        .font(.syne(.bold, size: 17, relativeTo: .headline))
                        .contentTransition(.numericText())
                }
                .foregroundStyle(g.mistakes > 0 ? Color.danger : Color.textSecondary)
                .padding(.horizontal, 14).frame(height: 36)
                .cardBackground(g.mistakes > 0 ? ThemeColor(.dangerSoft) : .card, cornerRadius: 12)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(s.mistakeLimit ? Text("Mistakes \(g.mistakes) of \(GameRules.maxMistakes)") : Text("Mistakes \(g.mistakes)"))
            }
            Spacer()
            if s.timer {
                HStack(spacing: 8) {
                    Text("TIME").font(.caption.weight(.semibold)).tracking(1.6).foregroundStyle(Color.textSecondary)
                    Text(formatTime(g.time))
                        .font(.syne(.bold, size: 17, relativeTo: .headline).monospacedDigit())
                }
                .padding(.horizontal, 14).frame(height: 36)
                .cardBackground(cornerRadius: 12)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Time \(formatTime(g.time))")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// A small video glyph on the hint icon: a video can earn one more hint.
private struct VideoBadge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        Image(systemName: "play.rectangle.fill")
            .font(.system(size: 13, weight: .semibold))
            .symbolRenderingMode(.palette)
            .foregroundStyle(Color.onAccent, Color.accentColor)
            .padding(2)
            .background(ThemeColor.card, in: .rect(cornerRadius: 5))
            .scaleEffect(shown || reduceMotion ? 1 : 0.3)
            .opacity(shown || reduceMotion ? 1 : 0)
            .onAppear { withAnimation(.spring(duration: 0.4, bounce: 0.5)) { shown = true } }
            .accessibilityHidden(true)
    }
}

/// Shown over the board while a video the player asked for is still loading.
private struct VideoLoading: View {
    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("Loading video…").font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .glassEffect(.regular, in: .capsule)
        .transition(.opacity)
    }
}

private struct PausedOverlay: View {
    var resume: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("Paused").font(.syne(.extraBold, size: 28, relativeTo: .title))
            Button("Resume", systemImage: "play.fill", action: resume)
                .buttonStyle(.glassProminent)
                .controlSize(.large)
        }
    }
}

// MARK: Tools

private struct ToolRow: View {
    var session: PlaySession

    var body: some View {
        HStack(spacing: 10) {
            ToolButton(title: "Undo", icon: "arrow.uturn.backward") { session.undo() }
                .disabled(session.game.history.isEmpty)
            ToolButton(title: "Erase", icon: "eraser") { session.erase() }
            ToolButton(title: "Notes", icon: "pencil", on: session.notesMode) { session.toggleNotesMode() }
                .accessibilityValue(session.notesMode ? "On" : "Off")
            if session.offersVideoHint {
                ToolButton(title: "Hint", icon: "lightbulb", videoBadge: true) { session.askHint() }
                    .accessibilityValue("Watch a video for one more")
            } else {
                ToolButton(title: "Hint", icon: "lightbulb", badge: session.hintsLeft) { session.askHint() }
                    .accessibilityValue("\(session.hintsLeft) left")
            }
        }
        .disabled(!session.game.isActive)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

private struct ToolButton: View {
    var title: LocalizedStringKey
    var icon: String
    var on = false
    var badge: Int?
    /// Out of hints, with a video able to earn one more: a small video badge on the icon.
    var videoBadge = false
    var action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.title3)
                    .overlay(alignment: .bottomTrailing) {
                        if videoBadge { VideoBadge().offset(x: 11, y: 6) }
                    }
                Text(title).font(.footnote)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .foregroundStyle(on ? Color.onAccent : Color.primary.opacity(isEnabled ? 0.85 : 0.35))
            .cardBackground(on ? ThemeColor(.accentColor) : .card, cornerRadius: 16)
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text("\(badge)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.onAccent)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(Color.accentColor, in: .circle)
                        .offset(x: 4, y: -6)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: Number pad

private struct NumberPad: View {
    var session: PlaySession
    /// The key under the finger, which sinks a little while held, so the lock is felt coming.
    @State private var pressing: Int?

    /// How long a hold takes to lock a number: short, so it doesn't feel like waiting.
    private static let lockHold = 0.22

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...9, id: \.self) { d in
                let left = session.game.remaining(d)
                let locked = session.lockedDigit == d
                VStack(spacing: 2) {
                    Text("\(d)")
                        .font(.syne(.bold, size: 30, relativeTo: .title))
                    Text(left > 0 ? "\(left)" : " ")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(locked ? Color.onAccent.opacity(0.8) : Color.textSecondary)
                }
                .foregroundStyle(locked ? Color.onAccent : Color.accentColor)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(locked ? Color.accentColor : .clear, in: .rect(cornerRadius: 14))
                .opacity(left == 0 && !locked ? 0.25 : 1)
                .scaleEffect(pressing == d ? 0.92 : 1)
                .animation(.snappy(duration: Self.lockHold), value: pressing)
                .contentShape(.rect)
                .onTapGesture { session.digit(d) }
                .onLongPressGesture(minimumDuration: Self.lockHold) {
                    pressing = nil
                    session.longPress(d)
                } onPressingChanged: { down in
                    pressing = down ? d : (pressing == d ? nil : pressing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(d)")
                .accessibilityValue(locked ? "locked, \(left) left" : "\(left) left")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { session.digit(d) }
                .accessibilityAction(named: locked ? "Unlock" : "Lock") { session.longPress(d) }
            }
        }
        .disabled(!session.game.isActive)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

private struct LockCaption: View {
    var digit: Int

    var body: some View {
        Label {
            Text(digit != 0 ? "\(digit) locked · tap an empty cell to place it" : "Hold a number to lock it")
        } icon: {
            Image(systemName: digit != 0 ? "checkmark" : "hand.tap")
                .foregroundStyle(Color.accentColor)
        }
        .font(.footnote)
        .foregroundStyle(Color.textSecondary)
        .animation(.default, value: digit)
    }
}
