import AppIntents
import SudokuEngine
import SudokuGame
import SwiftUI
import WidgetKit

/// Today's daily on the Home Screen: not started, in progress or solved, and the streak.
/// The medium size adds this week, as the Daily calendar.
struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "daily", provider: SnapshotProvider()) { entry in
            DailyWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetCard(pureBlack: entry.pureBlack) }
                .environment(\.pureBlack, entry.pureBlack)
                .widgetURL(Links.daily)
        }
        .configurationDisplayName("Daily challenge")
        .description("Today's puzzle and your streak.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct DailyWidgetView: View {
    let entry: SnapshotEntry
    /// The size to draw, when not drawn by WidgetKit (the app's widget gallery for screenshots).
    var size: WidgetFamily?
    @Environment(\.widgetFamily) private var widgetFamily
    private var family: WidgetFamily { size ?? widgetFamily }

    private var eyebrow: String {
        String(localized: "Daily") + " · " + entry.date.formatted(Date.FormatStyle(calendar: .gregorian).month(.abbreviated).day())
    }

    var body: some View {
        if family == .systemMedium { medium } else { small }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetEyebrow(text: eyebrow)
            state.padding(.top, 10)
            Spacer(minLength: 4)
            StreakLabel(days: entry.streak)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Solved (check, score and time), in progress (ring), or not started (level and Play).
    @ViewBuilder private var state: some View {
        if let r = entry.solvedToday {
            HStack(spacing: 12) {
                Image(systemName: "checkmark")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor, in: .rect(cornerRadius: 13))
                    .widgetAccentable()
                VStack(alignment: .leading, spacing: 2) {
                    WidgetTitle(text: String(localized: "Solved"), size: 16).lineLimit(1)
                    Text("\(r.score.formatted()) · \(clock(r.time))")
                        .font(.system(size: 12.5)).foregroundStyle(Color.textSecondary).monospacedDigit()
                }
            }
        } else if let g = entry.dailyInProgress {
            HStack(spacing: 10) {
                ProgressRing(value: g.progress, size: 54)
                VStack(alignment: .leading, spacing: 2) {
                    WidgetTitle(text: g.level.title, size: 16).lineLimit(1).minimumScaleFactor(0.6)
                    Text(clock(g.time)).font(.system(size: 12.5)).foregroundStyle(Color.textSecondary).monospacedDigit()
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 3) {
                WidgetTitle(text: String(localized: "Today's puzzle"), size: family == .systemMedium ? 21 : 18)
                Text(entry.todaysLevel.map { "\($0.title) · " + String(localized: "not started") } ?? "")
                    .font(.system(size: 12.5)).foregroundStyle(Color.textSecondary)
            }
        }
    }

    private var medium: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                WidgetEyebrow(text: eyebrow)
                state.padding(.top, 8)
                Spacer(minLength: 6)
                if entry.solvedToday == nil {
                    WidgetButtonLabel(text: entry.dailyInProgress == nil ? String(localized: "Play") : String(localized: "Continue"))
                }
            }
            .frame(width: 140, alignment: .leading)
            VStack(spacing: 0) {
                WeekStrip(entry: entry)
                Spacer(minLength: 6)
                HStack {
                    StreakLabel(days: entry.streak)
                    Spacer(minLength: 4)
                    let m = entry.snapshot.month(today: entry.date, calendar: entry.calendar)
                    Text("\(m.solved) of \(m.days)")
                        .font(.system(size: 12)).foregroundStyle(Color.textSecondary).monospacedDigit()
                }
            }
        }
    }
}

/// This week, solved days ticked and today filled, as the Daily calendar.
struct WeekStrip: View {
    let entry: SnapshotEntry

    private var days: [Date] {
        let cal = entry.calendar
        let start = cal.dateInterval(of: .weekOfYear, for: entry.date)?.start ?? entry.date
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        let cal = entry.calendar
        Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            GridRow {
                ForEach(days, id: \.self) { d in
                    Text(d.formatted(Date.FormatStyle(calendar: cal).weekday(.narrow)))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                }
            }
            GridRow {
                ForEach(days, id: \.self) { d in day(d) }
            }
        }
    }

    private func day(_ d: Date) -> some View {
        let key = WidgetSnapshot.key(d, entry.calendar)
        let today = key == entry.today, solved = entry.snapshot.daily[key] != nil, future = key > entry.today
        return Text("\(entry.calendar.component(.day, from: d))")
            .font(.system(size: 12.5, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(today ? Color.onAccent : future ? Color.textSecondary.opacity(0.5) : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 30)
            .background {
                if today { RoundedRectangle(cornerRadius: 9).fill(Color.accentColor).widgetAccentable() }
                else if solved { RoundedRectangle(cornerRadius: 9).fill(Color.accentSoft) }
            }
            .overlay(alignment: .topTrailing) {
                if solved && !today {
                    Image(systemName: "checkmark")
                        .font(.system(size: 6.5, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                        .padding(3)
                        .widgetAccentable()
                }
            }
    }
}

// MARK: Lock Screen

enum LockShows: String, AppEnum {
    case grid, streak

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [LockShows: DisplayRepresentation] = [
        .grid: "Today's grid", .streak: "Streak",
    ]
}

struct DailyLockIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Daily challenge"
    static let description = IntentDescription("Today's daily, box by box, or your streak.")

    @Parameter(title: "Show", default: .grid)
    var shows: LockShows
}

struct DailyLockEntry: TimelineEntry {
    let date: Date
    let base: SnapshotEntry
    let shows: LockShows
}

struct DailyLockProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DailyLockEntry { DailyLockEntry(date: .now, base: .preview, shows: .grid) }
    func snapshot(for configuration: DailyLockIntent, in context: Context) async -> DailyLockEntry {
        DailyLockEntry(date: .now, base: context.isPreview ? .preview : .load(), shows: configuration.shows)
    }
    func timeline(for configuration: DailyLockIntent, in context: Context) async -> Timeline<DailyLockEntry> {
        let t = SnapshotEntry.timeline { SnapshotEntry.load(at: $0) }
        return Timeline(entries: t.entries.map { DailyLockEntry(date: $0.date, base: $0, shows: configuration.shows) }, policy: t.policy)
    }
}

/// The square Lock Screen widget: today's daily as the 3×3 boxes, filled as they're completed
/// (a check once solved), or the streak.
struct DailyLockWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "dailyLock", intent: DailyLockIntent.self, provider: DailyLockProvider()) { entry in
            DailyLockView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
                .widgetURL(Links.daily)
        }
        .configurationDisplayName("Daily challenge")
        .description("Today's daily, box by box, or your streak.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct DailyLockView: View {
    let entry: DailyLockEntry

    var body: some View {
        switch entry.shows {
        case .streak:
            VStack(spacing: 0) {
                Image(systemName: "flame").font(.system(size: 19, weight: .semibold))
                Text("\(entry.base.streak)").font(.syneFixed(.extraBold, size: 22))
            }
            .accessibilityLabel(Text("\(entry.base.streak)-day streak"))
        case .grid:
            boxes
        }
    }

    private var boxes: some View {
        let solved = entry.base.solvedToday != nil
        let done = solved ? Array(repeating: true, count: 9) : entry.base.dailyInProgress?.boxes ?? Array(repeating: false, count: 9)
        // no round backdrop: the boxes stand alone on the wallpaper, so they get the whole slot
        let size: CGFloat = 15, gap: CGFloat = 3
        return ZStack {
            Grid(horizontalSpacing: gap, verticalSpacing: gap) {
                ForEach(0..<3) { r in
                    GridRow {
                        ForEach(0..<3) { c in
                            let k = r * 3 + c
                            if solved && k == 4 {
                                Color.clear.frame(width: size, height: size)
                            } else if done[k] {
                                RoundedRectangle(cornerRadius: 4).fill(.primary).frame(width: size, height: size)
                            } else {
                                RoundedRectangle(cornerRadius: 4).strokeBorder(.primary, lineWidth: 1.6).frame(width: size, height: size)
                            }
                        }
                    }
                }
            }
            if solved {
                Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(solved ? Text("Daily solved") : Text("Daily: \(done.filter { $0 }.count) of 9 boxes"))
    }
}
