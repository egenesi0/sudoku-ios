import Foundation
import SudokuGame
import WidgetKit

/// Hands the widgets (Widgets/) what they show: the game in progress, the recent dailies and
/// the open levels, as a WidgetSnapshot in the shared App Group. Written when the game or the
/// records are saved; the widgets are only asked to redraw when something they show changed.
@MainActor
enum WidgetShare {
    private static var last: WidgetSnapshot?

    static func publish(_ app: AppModel, redrawing: Bool = false) {
        guard !Launch.isScreenshot, let shared = UserDefaults(suiteName: WidgetSnapshot.appGroup) else { return }
        // five weeks: the week strip, this month's count and a streak that long
        let since = DateKey.string(for: Calendar.gregorian.date(byAdding: .day, value: -35, to: .now) ?? .now)
        var snap = WidgetSnapshot(game: app.game, records: app.records, since: since)
        // a streak longer than five weeks still reads right: keep every daily of the run
        if snap.daily.count >= 35 { snap.daily = app.records.daily }
        let black = UserDefaults.standard.bool(forKey: "pureBlack")
        if shared.bool(forKey: WidgetSnapshot.pureBlackKey) != black { shared.set(black, forKey: WidgetSnapshot.pureBlackKey) }
        guard redrawing || snap != last else { return }
        let redraw = redrawing || last.map { visible($0) != visible(snap) } ?? true
        last = snap
        if let data = try? JSONEncoder().encode(snap) { shared.set(data, forKey: WidgetSnapshot.key) }
        if redraw { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// What the widgets draw from the snapshot: the time played changes every second and only
    /// shows on the next redraw (the app asks for one when it goes to the background).
    private static func visible(_ s: WidgetSnapshot) -> WidgetSnapshot {
        var s = s
        s.current?.time = 0
        return s
    }
}
