import StoreKit
import SwiftUI
import SudokuEngine
import SudokuGame

/// A page pushed from the Me tab.
enum MePage: Hashable {
    case stats, trophies, settings
}

/// The Me tab: a native grouped list. A summary of every level on top, then Statistics and
/// Trophies on their own pages, Game Center's leaderboards and achievements, the iCloud switch,
/// Settings and how to play, and the tip jar, rating and the web game.
struct MeView: View {
    @Bindable var app: AppModel
    @Bindable var router: Router
    @State private var showTips = Launch.screen == "tips"
    @AppStorage(AppModel.cloudEnabledKey) private var cloudOn = true
    @Environment(\.requestReview) private var requestReview

    private var stats: [LevelStats] { Level.allCases.map { app.records[$0] } }
    private var won: Int { stats.map(\.won).reduce(0, +) }
    private var started: Int { stats.map(\.started).reduce(0, +) }
    /// Daily months plus unlocked levels, as Android counts them.
    private var trophies: Int {
        Trophies.earned(app.records.daily).count + Unlocks.lockable.filter { app.records.trophies[$0.rawValue] != nil }.count
    }
    private var gameCenter: GameCenter { .shared }
    /// Game Center's count once it has said, else what the records show.
    private var achievementsDone: Int {
        gameCenter.completed ?? GameCenterGoals.progress(app.records).values.filter { $0 >= 100 }.count
    }

    var body: some View {
        List {
            Section {
                Text("Me")
                    .font(.syne(.extraBold, size: 44, relativeTo: .largeTitle))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                    .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 4, trailing: 4))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                Summary(won: won, streak: Trophies.dailyStreak(app.records.daily), trophies: trophies,
                        time: stats.map(\.totalTime).reduce(0, +))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .listSectionSeparator(.hidden)

            Section {
                NavigationLink(value: MePage.stats) {
                    MeRow(icon: "chart.bar", title: "Statistics", note: "Win rate, best times, last games") {
                        if started > 0 { Text(verbatim: "\(Int((Double(won) / Double(started) * 100).rounded()))%") }
                    }
                }
                NavigationLink(value: MePage.trophies) {
                    MeRow(icon: "trophy", title: "Trophies", note: "Unlock levels, solve every daily of a month") {
                        Text(verbatim: "\(trophies)")
                    }
                }
            } header: { MeHeader("Progress") }
            .listRowBackground(Color.card)

            Section {
                if gameCenter.signedIn || Launch.isScreenshot {
                    Button { gameCenter.open(.leaderboards) } label: {
                        MeRow(icon: "list.number", title: "Leaderboards", note: "Best times and daily streak") {
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        }
                    }
                    Button { gameCenter.open(.achievements) } label: {
                        MeRow(icon: "rosette", title: "Achievements", note: achievementsNote) {
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        }
                    }
                } else {
                    MeRow(icon: "gamecontroller", title: "Game Center", note: "Sign in to Game Center in the Settings app") {
                        EmptyView()
                    }
                }
            } header: { MeHeader("Game Center") }
            .listRowBackground(Color.card)

            Section {
                MeRow(icon: "icloud", title: "Sync with iCloud", note: cloudNote) {
                    Toggle("Sync with iCloud", isOn: Binding(
                        get: { cloudOn },
                        set: { on in
                            cloudOn = on
                            app.setCloud(enabled: on)
                        }))
                    .labelsHidden()
                }
            } header: { MeHeader("iCloud") }
            .listRowBackground(Color.card)

            Section {
                NavigationLink(value: MePage.settings) {
                    MeRow(icon: "gearshape", title: "Settings", note: "Reminder, game and sound") { EmptyView() }
                }
                Button { router.showOnboarding = true } label: {
                    MeRow(icon: "questionmark.circle", title: "How to play", note: nil) { EmptyView() }
                }
            } header: { MeHeader("App") }
            .listRowBackground(Color.card)

            Section {
                Button { showTips = true } label: {
                    MeRow(icon: "cup.and.saucer", title: "Support Sudoku", note: "Leave a tip") {
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    }
                }
                Button { requestReview() } label: {
                    MeRow(icon: "star", title: "Rate on the App Store", note: nil) {
                        Image(systemName: "arrow.up.forward.square").font(.footnote)
                    }
                }
                Link(destination: URL(string: "https://sudoku.egenesio.com")!) {
                    MeRow(icon: "safari", title: "Play on the web", note: nil) {
                        Image(systemName: "arrow.up.forward.square").font(.footnote)
                    }
                }
            } header: { MeHeader("More") } footer: {
                Text("Version \(Self.version)")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
            }
            .listRowBackground(Color.card)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.appBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .foregroundStyle(Color.primary)
        .navigationDestination(for: MePage.self) { page in
            switch page {
            case .stats: StatsView(app: app)
            case .trophies: TrophiesView(records: app.records)
            case .settings: SettingsView(app: app, router: router)
            }
        }
        .sheet(isPresented: $showTips) { TipJarSheet() }
    }

    private var achievementsNote: LocalizedStringKey {
        "\(achievementsDone) of \(GameCenterGoals.achievements.count) earned"
    }

    private var cloudNote: LocalizedStringKey {
        AppModel.cloudAvailable || Launch.isScreenshot
            ? "Progress and settings on all your devices"
            : "Sign in to iCloud in the Settings app"
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

/// A Me row: a line icon in an accent square, the title with an optional note, and a trailing value.
private struct MeRow<Trailing: View>: View {
    var icon: String
    var title: LocalizedStringKey
    var note: LocalizedStringKey?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 14) {
            IconTile(systemName: icon, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).foregroundStyle(Color.primary)
                if let note { Text(note).font(.footnote).foregroundStyle(Color.textSecondary) }
            }
            Spacer(minLength: 8)
            trailing.foregroundStyle(Color.textSecondary)
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Section titles as in Settings: small, bold, accent, uppercase.
private struct MeHeader: View {
    var title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .font(.caption.weight(.bold)).tracking(2)
            .textCase(.uppercase)
            .foregroundStyle(Color.accentColor)
    }
}

/// Every level together: games won, the daily streak, trophies and time spent solving.
private struct Summary: View {
    var won: Int
    var streak: Int
    var trophies: Int
    var time: Int

    var body: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                tile("checkmark.seal", "Games won", formatNumber(won))
                tile("flame", "Daily streak", "\(streak)")
            }
            GridRow {
                tile("trophy", "Trophies", "\(trophies)", gold: trophies > 0)
                tile("clock", "Time solving", time > 0 ? Self.hours(time) : "–")
            }
        }
    }

    private func tile(_ icon: String, _ eyebrow: LocalizedStringKey, _ value: String, gold: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.caption.weight(.bold))
                Eyebrow(eyebrow, color: gold ? .gold : .textSecondary)
            }
            .foregroundStyle(gold ? Color.gold : Color.textSecondary)
            Text(value)
                .font(.syne(.extraBold, size: 30, relativeTo: .title))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(fill: gold ? Color.goldSoft : Color.card)
        .accessibilityElement(children: .combine)
    }

    /// "12h 4m", localized.
    static func hours(_ seconds: Int) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds >= 3600 ? [.hours, .minutes] : [.minutes, .seconds]
        return Duration.seconds(seconds).formatted(.units(allowed: units, width: .narrow, maximumUnitCount: 2))
    }
}

/// Statistics for one level (mockups ios-5 and ios-15), the level menu top right, and the last
/// 10 games.
struct StatsView: View {
    @Bindable var app: AppModel
    @AppStorage("me.level") private var levelName = Level.easy.rawValue
    @State private var askReset = false

    private var level: Level { Level(rawValue: levelName) ?? .easy }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                StatsCards(stats: app.records[level], history: app.records.history.filter { $0.lv == level })
                LastGames(games: Array(app.records.history.filter { $0.lv == level }.suffix(10)))
                Button("Reset statistics", role: .destructive) { askReset = true }
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .animation(.snappy(duration: 0.25), value: levelName)
        .confirmationDialog("Reset all statistics? This can't be undone.", isPresented: $askReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { withAnimation(.snappy) { app.resetStats() } }
        } message: {
            Text("Every level's numbers and your last games go, also on your other devices. Daily puzzles and trophies stay.")
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Stats")
                .font(.syne(.extraBold, size: 44, relativeTo: .largeTitle))
                .lineLimit(1).minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Menu {
                Picker("Level", selection: $levelName) {
                    ForEach(Level.allCases, id: \.self) { Text($0.title).tag($0.rawValue) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(level.title)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold))
                }
                .font(.headline)
                .padding(.horizontal, 6)
                .frame(minHeight: 36)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Level, \(level.title)")
        }
        .padding(.top, 8)
    }
}

/// The trophies on their own page: the four level trophies, then this month's dailies and
/// every month earned.
struct TrophiesView: View {
    var records: Records
    private var daily: [String: DailyResult] { records.daily }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Trophies")
                    .font(.syne(.extraBold, size: 44, relativeTo: .largeTitle))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 8)
                LevelTrophies(records: records)
                MonthProgress(daily: daily)
                Trophies(daily: daily)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// How many of this month's dailies are solved so far.
private struct MonthProgress: View {
    var daily: [String: DailyResult]

    var body: some View {
        let cal = Calendar.current
        let days = cal.range(of: .day, in: .month, for: .now)?.count ?? 30
        let month = String(DateKey.today.prefix(7))
        let solved = daily.keys.filter { $0.hasPrefix(month) }.count
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("This month", color: .textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "\(solved)").font(.syne(.extraBold, size: 34, relativeTo: .title))
                Text("of \(String(days))").font(.title3).foregroundStyle(Color.textSecondary)
            }
            ProgressView(value: Double(solved), total: Double(days))
                .tint(Color.gold)
        }
        .card()
        .accessibilityElement(children: .combine)
    }
}

// MARK: Cards

private struct StatsCards: View {
    var stats: LevelStats
    var history: [HistoryEntry]

    private var rate: Int { stats.started == 0 ? 0 : Int((Double(stats.won) / Double(stats.started) * 100).rounded()) }
    private var average: Int { stats.won == 0 ? 0 : Int((Double(stats.totalTime) / Double(stats.won)).rounded()) }

    /// This month's average win time minus the all-time average (native/ui.js stats cards).
    private var monthDelta: Int? {
        let month = String(DateKey.today.prefix(7))
        let wins = history.filter { $0.r == .won && $0.d.hasPrefix(month) }
        guard average > 0, !wins.isEmpty else { return nil }
        let m = Double(wins.map(\.t).reduce(0, +)) / Double(wins.count)
        return Int(m.rounded()) - average
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(Color.primary.opacity(0.08), lineWidth: 9)
                    Circle().trim(from: 0, to: CGFloat(rate) / 100)
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(rate)%").font(.syneFixed(.bold, size: 20))
                }
                .frame(width: 72, height: 72)
                .animation(.snappy, value: rate)
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Win rate", color: .textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(formatNumber(stats.won)).font(.syne(.extraBold, size: 34, relativeTo: .title))
                        Text("of \(formatNumber(stats.started))").font(.title3).foregroundStyle(Color.textSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .card()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Win rate \(rate) percent, \(stats.won) of \(stats.started) won")

            HStack(spacing: 12) {
                tile(icon: "trophy", eyebrow: "Best time", value: stats.bestTime > 0 ? formatTime(stats.bestTime) : "–",
                     note: stats.bestDate.isEmpty ? nil : Text(shortDate(stats.bestDate)), gold: stats.bestTime > 0)
                tile(eyebrow: "Average", value: average > 0 ? formatTime(average) : "–",
                     note: monthDelta.map { d in
                         Text("\(d <= 0 ? "−" : "+")\(formatTime(abs(d))) this month")
                             .foregroundStyle(d <= 0 ? Color.accentColor : Color.textSecondary)
                     })
            }
            HStack(spacing: 12) {
                tile(eyebrow: "Best score", value: stats.bestScore > 0 ? formatNumber(stats.bestScore) : "–",
                     note: stats.won > 0 ? Text("\(stats.perfect) with no mistakes") : nil)
                tile(eyebrow: "Streak", value: "\(stats.streak)",
                     note: stats.bestStreak > 0 ? Text("best \(stats.bestStreak)") : nil)
            }
        }
    }

    private func tile(icon: String? = nil, eyebrow: LocalizedStringKey, value: String, note: Text?, gold: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let icon, gold { Image(systemName: icon).font(.caption.weight(.bold)).foregroundStyle(Color.gold) }
                Eyebrow(eyebrow, color: gold ? .gold : .textSecondary)
            }
            Text(value)
                .font(.syne(.extraBold, size: 30, relativeTo: .title))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            (note ?? Text(" "))
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(fill: gold ? Color.goldSoft : Color.card)
        .accessibilityElement(children: .combine)
    }

    private func shortDate(_ key: String) -> String {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { return key }
        return d.formatted(.dateTime.day().month(.abbreviated))
    }
}

/// The last 10 games of the level as bars: height is the time, a lost or quit game a short red bar,
/// the newest in accent.
private struct LastGames: View {
    var games: [HistoryEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Last 10 games", color: .textSecondary).padding(.top, 10)
            Group {
                if games.isEmpty {
                    Text("Finished games of this level show up here.")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    let longest = max(games.filter { $0.r == .won }.map(\.t).max() ?? 1, 1)
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(Array(games.enumerated()), id: \.offset) { k, g in
                            let won = g.r == .won
                            RoundedRectangle(cornerRadius: 8)
                                .fill(!won ? Color.danger.opacity(0.75) : k == games.count - 1 ? Color.accentColor : Color.accentColor.opacity(0.45))
                                .frame(height: won ? max(18, 130 * CGFloat(g.t) / CGFloat(longest)) : 18)
                                .frame(maxWidth: 44)
                                .accessibilityElement()
                                .accessibilityLabel(won ? "Won in \(formatTime(g.t))" : "Lost")
                        }
                        ForEach(games.count..<10, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)).frame(height: 18).frame(maxWidth: 44)
                        }
                    }
                    .frame(height: 140, alignment: .bottom)
                }
            }
            .card()
            if !games.isEmpty {
                Text("Bar height is the solve time. Red marks a lost game.")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }
}

/// A trophy for every month with all its dailies solved (the web game's trophies).
struct Trophies: View {
    var daily: [String: DailyResult]

    private var earned: [String] { Self.earned(daily) }

    /// Months (YYYY-MM, newest first) with every daily solved.
    static func earned(_ daily: [String: DailyResult]) -> [String] {
        DailyCalendar.completedMonths(daily)
    }

    /// Dailies solved in a row up to today (or yesterday, while today's is still open).
    static func dailyStreak(_ daily: [String: DailyResult], calendar cal: Calendar = .current) -> Int {
        var day = Date.now
        if daily[DateKey.string(for: day)] == nil, let y = cal.date(byAdding: .day, value: -1, to: day) { day = y }
        var n = 0
        while daily[DateKey.string(for: day)] != nil, let prev = cal.date(byAdding: .day, value: -1, to: day) {
            n += 1
            day = prev
        }
        return n
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Daily trophies", color: .textSecondary).padding(.top, 10)
            Group {
                if earned.isEmpty {
                    HStack(spacing: 14) {
                        Image(systemName: "trophy")
                            .font(.title3)
                            .foregroundStyle(Color.gold)
                            .frame(width: 44, height: 44)
                            .background(Color.goldSoft, in: .rect(cornerRadius: 12))
                        Text("Solve every daily of a month to earn its trophy.")
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 10)], spacing: 10) {
                        ForEach(earned, id: \.self) { mk in
                            VStack(spacing: 6) {
                                Image(systemName: "trophy.fill").font(.title2).foregroundStyle(Color.gold)
                                Text(monthTitle(mk)).font(.footnote.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity, minHeight: 76)
                            .background(Color.goldSoft, in: .rect(cornerRadius: 14))
                        }
                    }
                }
            }
            .card()
        }
    }

    private func monthTitle(_ mk: String) -> String {
        let p = mk.split(separator: "-").compactMap { Int($0) }
        guard p.count == 2, let d = Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: 1)) else { return mk }
        return d.formatted(.dateTime.month(.abbreviated).year())
    }
}

extension View {
    /// The app's rounded card.
    func card(fill: Color = .card) -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: .rect(cornerRadius: 24))
    }
}
