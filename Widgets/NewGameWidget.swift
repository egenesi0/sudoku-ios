import AppIntents
import SudokuEngine
import SudokuGame
import SwiftUI
import WidgetKit

/// The level the small New game widget starts, picked in Edit Widget.
enum LevelChoice: String, AppEnum {
    case random, easy, medium, hard, expert, master, extreme

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Level"
    static let caseDisplayRepresentations: [LevelChoice: DisplayRepresentation] = [
        .random: "Random", .easy: "Easy", .medium: "Medium", .hard: "Hard",
        .expert: "Expert", .master: "Master", .extreme: "Extreme",
    ]

    var level: Level? { Level(rawValue: rawValue) }
}

struct NewGameIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "New game"
    static let description = IntentDescription("Start a game at the level you pick, or a random one.")

    @Parameter(title: "Level", default: .random)
    var level: LevelChoice
}

struct NewGameEntry: TimelineEntry {
    let date: Date
    let base: SnapshotEntry
    let choice: LevelChoice
}

struct NewGameProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> NewGameEntry { NewGameEntry(date: .now, base: .preview, choice: .random) }
    func snapshot(for configuration: NewGameIntent, in context: Context) async -> NewGameEntry {
        NewGameEntry(date: .now, base: context.isPreview ? .preview : .load(), choice: configuration.level)
    }
    func timeline(for configuration: NewGameIntent, in context: Context) async -> Timeline<NewGameEntry> {
        let t = SnapshotEntry.timeline { SnapshotEntry.load(at: $0) }
        return Timeline(entries: t.entries.map { NewGameEntry(date: $0.date, base: $0, choice: configuration.level) }, policy: t.policy)
    }
}

struct NewGameWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "newGame", intent: NewGameIntent.self, provider: NewGameProvider()) { entry in
            NewGameView(entry: entry)
                .containerBackground(for: .widget) { WidgetCard(pureBlack: entry.base.pureBlack) }
                .environment(\.pureBlack, entry.base.pureBlack)
        }
        .configurationDisplayName("New game")
        .description("Start a game at any level, or a random one.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct NewGameView: View {
    let entry: NewGameEntry
    /// The size to draw, when not drawn by WidgetKit (the app's widget gallery for screenshots).
    var size: WidgetFamily?
    @Environment(\.widgetFamily) private var widgetFamily
    private var family: WidgetFamily { size ?? widgetFamily }

    private var snap: WidgetSnapshot { entry.base.snapshot }

    var body: some View {
        switch family {
        case .systemMedium: medium
        default:
            // a game in progress: continue it rather than throw it away
            if let g = snap.current { continueSmall(g) } else { small }
        }
    }

    private var small: some View {
        let level = entry.choice.level
        let locked = level.map { !snap.open.contains($0) } ?? false
        return VStack(alignment: .leading, spacing: 0) {
            Image(systemName: level == nil ? "shuffle" : "square.grid.3x3.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 34, height: 34)
                .background(Color.accentSoft, in: .rect(cornerRadius: 10))
                .widgetAccentable()
            WidgetTitle(text: String(localized: "New game"), size: 19).padding(.top, 10)
            HStack(spacing: 4) {
                if locked { Image(systemName: "lock.fill").imageScale(.small) }
                Text(level?.title ?? String(localized: "Random level"))
            }
            .font(.system(size: 12.5))
            .foregroundStyle(Color.textSecondary)
            .padding(.top, 2)
            Spacer(minLength: 6)
            WidgetButtonLabel(text: String(localized: "Play"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(Links.new(locked ? nil : level))
    }

    private func continueSmall(_ g: WidgetSnapshot.Current) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetEyebrow(text: String(localized: "Continue"))
            WidgetTitle(text: g.mode == .daily ? String(localized: "Daily") : g.level.title).padding(.top, 6)
            Text("\(clock(g.time)) · \(g.left) to go")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.textSecondary)
                .monospacedDigit()
                .padding(.top, 2)
            Spacer(minLength: 6)
            ProgressView(value: g.progress)
                .tint(.accentColor)
                .widgetAccentable()
            Text("Tap to keep playing")
                .font(.system(size: 11))
                .foregroundStyle(Color.textSecondary)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(Links.resume)
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                WidgetEyebrow(text: "Sudoku")
                WidgetTitle(text: String(localized: "New game")).padding(.top, 6)
                Spacer(minLength: 6)
                Link(destination: Links.new(nil)) {
                    WidgetButtonLabel(text: String(localized: "Random"), symbol: "shuffle")
                }
            }
            .frame(width: 118, alignment: .leading)
            Grid(horizontalSpacing: 7, verticalSpacing: 7) {
                ForEach(0..<3) { row in
                    GridRow {
                        ForEach(0..<2) { col in
                            chip(Level.allCases[row * 2 + col])
                        }
                    }
                }
            }
        }
    }

    private func chip(_ level: Level) -> some View {
        let open = snap.open.contains(level)
        return Link(destination: Links.new(level)) {
            HStack(spacing: 5) {
                if !open { Image(systemName: "lock.fill").imageScale(.small) }
                Text(level.title).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(open ? Color.primary : Color.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ThemeColor.card2, in: .rect(cornerRadius: 12))
            .opacity(open ? 1 : 0.75)
        }
    }
}
