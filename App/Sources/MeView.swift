import SwiftUI
import SudokuEngine
import SudokuGame

/// The Me tab: Stats for one level (mockups ios-5 and ios-15) with the level menu top right,
/// the last 10 games and the daily trophies, and a Settings button that opens Settings.
struct MeView: View {
    @Bindable var app: AppModel
    @Bindable var router: Router
    @AppStorage("me.level") private var levelName = Level.easy.rawValue

    private var level: Level { Level(rawValue: levelName) ?? .easy }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                StatsCards(stats: app.records[level], history: app.records.history.filter { $0.lv == level })
                LastGames(games: Array(app.records.history.filter { $0.lv == level }.suffix(10)))
                Trophies(daily: app.records.daily)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $router.showSettings) { SettingsView(app: app, router: router) }
        .animation(.snappy(duration: 0.25), value: levelName)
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
            Button("Settings", systemImage: "gearshape") { router.showSettings = true }
                .labelStyle(.iconOnly)
                .font(.title3)
                .frame(width: 30, height: 36)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
        }
        .padding(.top, 8)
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
private struct Trophies: View {
    var daily: [String: DailyResult]

    private var earned: [String] {
        let months = Set(daily.keys.map { String($0.prefix(7)) })
        return months.sorted(by: >).filter { mk in
            let p = mk.split(separator: "-").compactMap { Int($0) }
            guard p.count == 2, let first = Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: 1)),
                  let n = Calendar.current.range(of: .day, in: .month, for: first)?.count else { return false }
            return (1...n).allSatisfy { daily[String(format: "%@-%02d", mk, $0)] != nil }
        }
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
