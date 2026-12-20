import SudokuEngine
import SudokuGame
import SwiftUI
import WidgetKit

/// The app's snapshot as of the moment a widget draws, and that moment.
struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let pureBlack: Bool

    var calendar: Calendar { .gregorian }
    var today: String { WidgetSnapshot.key(date, calendar) }
    var streak: Int { snapshot.streak(today: date, calendar: calendar) }
    var solvedToday: DailyResult? { snapshot.daily[today] }
    var dailyInProgress: WidgetSnapshot.Current? { snapshot.dailyInProgress(today) }
    var todaysLevel: Level? { Daily.level(for: today) }

    /// What the app last wrote, or a fresh start before it ever ran.
    static func load(at date: Date = .now) -> SnapshotEntry {
        let shared = UserDefaults(suiteName: WidgetSnapshot.appGroup)
        let snap = shared?.data(forKey: WidgetSnapshot.key)
            .flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
            ?? WidgetSnapshot(current: nil, daily: [:], open: [.easy, .medium])
        return SnapshotEntry(date: date, snapshot: snap, pureBlack: shared?.bool(forKey: WidgetSnapshot.pureBlackKey) ?? false)
    }

    /// A made-up state for the widget gallery.
    static var preview: SnapshotEntry {
        let cal = Calendar.gregorian
        var daily: [String: DailyResult] = [:]
        for k in 1...4 {
            if let d = cal.date(byAdding: .day, value: -k, to: .now) {
                daily[WidgetSnapshot.key(d, cal)] = DailyResult(time: 640, score: 1500, level: .hard)
            }
        }
        return SnapshotEntry(date: .now, snapshot: WidgetSnapshot(current: nil, daily: daily, open: [.easy, .medium, .hard, .expert]),
                             pureBlack: false)
    }

    /// Now, then again at midnight, when the daily changes.
    static func timeline(_ make: (Date) -> SnapshotEntry) -> Timeline<SnapshotEntry> {
        let cal = Calendar.gregorian
        let midnight = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: .now) ?? .now)
        return Timeline(entries: [make(.now), make(midnight)], policy: .after(midnight))
    }
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { .preview }
    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(context.isPreview ? .preview : .load())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        completion(SnapshotEntry.timeline { SnapshotEntry.load(at: $0) })
    }
}

enum Links {
    static let daily = URL(string: "sudoku://daily")!
    static let resume = URL(string: "sudoku://continue")!
    static func new(_ level: Level?) -> URL {
        URL(string: "sudoku://new?level=\(level?.rawValue ?? "random")")!
    }
}

/// "4:12", "1:02:05".
func clock(_ seconds: Int) -> String {
    let h = seconds / 3600, m = seconds / 60 % 60, s = seconds % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
}

// MARK: Pieces

/// The widget's background: the app's card colour, black in dark mode with Pure black on.
struct WidgetCard: View {
    let pureBlack: Bool
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        scheme == .dark && pureBlack ? Color.black : Color.cardStandard
    }
}

struct WidgetEyebrow: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(1)
            .foregroundStyle(Color.accentColor)
            .widgetAccentable()
            .lineLimit(1)
    }
}

struct WidgetTitle: View {
    let text: String
    var size: CGFloat = 21
    var body: some View {
        Text(text)
            .font(.syneFixed(.extraBold, size: size))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
    }
}

/// The filled accent capsule ("Play", "Random").
struct WidgetButtonLabel: View {
    let text: String
    var symbol: String?
    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)) }
            Text(text).font(.system(size: 14, weight: .semibold))
        }
        .foregroundStyle(Color.onAccent)
        .frame(maxWidth: .infinity, minHeight: 36)
        .background(Color.accentColor, in: .capsule)
        .widgetAccentable()
    }
}

struct StreakLabel: View {
    let days: Int
    var body: some View {
        if days > 0 {
            Label {
                Text("\(days)-day streak").font(.system(size: 12.5, weight: .semibold))
            } icon: {
                Image(systemName: "flame").foregroundStyle(.orange)
            }
            .labelStyle(.titleAndIcon)
            .imageScale(.small)
        } else {
            Text("Solve it to start a streak")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.textSecondary)
                .lineLimit(2)
        }
    }
}

struct ProgressRing: View {
    let value: Double
    var size: CGFloat = 60
    var body: some View {
        ZStack {
            Circle().stroke(ThemeColor.card2, lineWidth: 7)
            Circle().trim(from: 0, to: max(0.02, value))
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
            Text(value, format: .percent.precision(.fractionLength(0)))
                .font(.system(size: 12.5, weight: .semibold))
                .monospacedDigit()
        }
        .frame(width: size, height: size)
    }
}
