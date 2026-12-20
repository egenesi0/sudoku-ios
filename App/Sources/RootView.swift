import SwiftUI
import SudokuEngine
import SudokuGame

enum AppTab: String, Hashable {
    case play, daily, me
}

/// Where the app is: the tab, and whether the play screen is open. Deep links and launch
/// arguments go through here.
@MainActor
@Observable
final class Router {
    let app: AppModel
    var tab: AppTab = .play
    /// The Play tab's navigation path: empty = Home, one entry = the play screen.
    var playPath: [Int] = []
    /// The Me tab's navigation path (Statistics, Trophies, Settings).
    var mePath: [MePage] = []
    /// How to play: on first launch, and from Settings.
    var showOnboarding = !UserDefaults.standard.bool(forKey: "onboarded") && !Launch.isScreenshot
    private(set) var session: PlaySession?
    /// A new game asked for by a link (widget, quick action) while a game is in progress:
    /// Home asks first, as for its own New game button.
    var pendingNew: Level?

    init(app: AppModel) {
        self.app = app
    }

    /// Opens the game in progress.
    func resume() {
        guard let g = app.resumable else { return }
        open(g)
    }

    func newGame(_ level: Level, seed: UInt32? = nil) {
        app.startClassic(level, seed: seed)
        if let g = app.game { open(g) }
    }

    /// Today's daily, or another day's from the calendar.
    func playDaily(_ date: String? = nil) {
        app.startDaily(date)
        if let g = app.game { open(g) }
    }

    private func open(_ g: Game) {
        session = PlaySession(app: app, game: g)
        tab = .play
        playPath = [(playPath.first ?? 0) + 1]
    }

    func closeGame() {
        playPath = []
    }

    /// sudoku://daily, sudoku://new?level=hard, sudoku://new?level=random, sudoku://stats
    /// (also com.egenesio.sudoku://, the 1.x scheme).
    func handle(_ url: URL) {
        let host = url.host() ?? ""
        switch host {
        case "daily":
            playDaily()
        case "new":
            let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "level" }?.value
            // a locked or random level becomes a random open one
            let open = Level.allCases.filter(app.isOpen)
            let level = q.flatMap(Level.init(rawValue:)).flatMap { app.isOpen($0) ? $0 : nil } ?? open.randomElement() ?? .easy
            if app.wouldReplace() {
                tab = .play
                playPath = []
                pendingNew = level
            } else {
                newGame(level)
            }
        case "continue", "play":
            resume()
        case "stats":
            playPath = []
            tab = .me
            mePath = [.stats]
        case "me":
            playPath = []
            tab = .me
        default:
            break
        }
    }
}

struct RootView: View {
    @State private var app: AppModel
    @State private var router: Router
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("pureBlack") private var pureBlack = false
    @Environment(\.scenePhase) private var scenePhase
    /// The unlocked level whose "New trophy" sheet is up.
    @State private var announcing: Level?

    init() {
        let app = AppModel(defaults: Launch.isScreenshot ? Launch.screenshotDefaults : .standard)
        _app = State(initialValue: app)
        _router = State(initialValue: Router(app: app))
    }

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            Tab("Play", systemImage: "square.grid.3x3.fill", value: AppTab.play) {
                NavigationStack(path: $router.playPath) {
                    HomeView(app: app, router: router)
                        .navigationDestination(for: Int.self) { _ in
                            if let s = router.session {
                                PlayScreen(session: s, onExit: { router.closeGame() }, onNewGame: { router.newGame($0) })
                            }
                        }
                }
            }
            Tab("Daily", systemImage: "calendar", value: AppTab.daily) {
                NavigationStack {
                    DailyView(app: app, router: router)
                }
            }
            Tab("Me", systemImage: "person.crop.circle", value: AppTab.me) {
                NavigationStack(path: $router.mePath) {
                    MeView(app: app, router: router)
                }
            }
        }
        .tint(.accentColor)
        .overlay {
            if Launch.screen == "widgets" { WidgetGallery() }
        }
        .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
        .onOpenURL { router.handle($0) }
        // a win that opens a level: its trophy comes up over the win screen, a moment later
        .onChange(of: app.unlocked) { _, list in
            guard announcing == nil, !list.isEmpty else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.2))
                if announcing == nil { announcing = app.unlocked.first }
            }
        }
        .sheet(isPresented: Binding(get: { announcing != nil }, set: { if !$0 { unlockSeen() } })) {
            if let lv = announcing {
                UnlockSheet(level: lv) { unlockSeen() }
                    .presentationDetents([.height(440)])
                    .presentationCornerRadius(32)
                    .sheetBackground()
            }
        }
        .fullScreenCover(isPresented: $router.showOnboarding) {
            OnboardingView {
                if !Launch.isScreenshot { UserDefaults.standard.set(true, forKey: "onboarded") }
                router.showOnboarding = false
            }
        }
        // Game Center signs in, and Google's consent form comes up where it's required (for the
        // optional videos), once How to play is out of the way
        .onChange(of: router.showOnboarding, initial: true) { _, showing in
            guard !showing && !Launch.isScreenshot else { return }
            let model = app
            GameCenter.shared.start { model.records }
            AdsManager.shared.start()
        }
        .onChange(of: QuickActions.shared.pending, initial: true) { _, url in
            guard let url else { return }
            QuickActions.shared.pending = nil
            router.handle(url)
        }
        .task {
            Launch.apply(to: router)
            if !Launch.isScreenshot && AppModel.cloudEnabled { app.setCloud(enabled: true) }
        }
        .onChange(of: pureBlack) { WidgetShare.publish(app, redrawing: true) }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active && !Launch.isScreenshot {
                app.rescheduleReminders()
                app.syncCloud()
                WidgetShare.publish(app)
            }
            if phase == .background {
                QuickActions.update(resumable: app.resumable != nil)
                WidgetShare.publish(app, redrawing: true)
            }
        }
        // last, so the sheets and covers above get it too
        .environment(\.pureBlack, pureBlack)
    }

    /// The trophy sheet was closed: on to the next level the same win opened, if any.
    private func unlockSeen() {
        guard announcing != nil else { return }
        if !app.unlocked.isEmpty { app.unlocked.removeFirst() }
        announcing = nil
        guard !app.unlocked.isEmpty else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.4))
            announcing = app.unlocked.first
        }
    }
}
