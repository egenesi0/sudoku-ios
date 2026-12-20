import Foundation
import SudokuEngine

/// What the Home and Lock Screen widgets show, written by the app into the shared App Group
/// whenever the game or the records change. The widgets work out "today" themselves when they
/// draw, so the snapshot stays right across midnight without the app running.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    /// The game in progress, if any.
    public struct Current: Codable, Equatable, Sendable {
        public var mode: GameMode
        /// The daily's day (YYYY-MM-DD), nil for a classic game.
        public var date: String?
        public var level: Level
        /// Seconds played.
        public var time: Int
        /// Cells filled with the right number, givens included.
        public var filled: Int
        /// Cells the player had to fill (81 minus the givens).
        public var toFill: Int
        /// Cells the player filled right.
        public var solved: Int
        /// The 3×3 boxes completed, left to right and top to bottom.
        public var boxes: [Bool]

        public init(_ g: Game) {
            mode = g.mode
            date = g.date
            level = g.level
            time = g.time
            let right = (0..<81).map { g.values[$0] != 0 && g.values[$0] == g.solution[$0] }
            filled = right.filter { $0 }.count
            toFill = g.puzzle.filter { $0 == 0 }.count
            solved = (0..<81).filter { g.puzzle[$0] == 0 && right[$0] }.count
            boxes = (0..<9).map { b in
                let r0 = b / 3 * 3, c0 = b % 3 * 3
                return (0..<9).allSatisfy { k in right[(r0 + k / 3) * 9 + c0 + k % 3] }
            }
        }

        /// 0...1, the share of the cells to fill that are filled.
        public var progress: Double { toFill == 0 ? 1 : Double(solved) / Double(toFill) }
        /// Cells still to fill.
        public var left: Int { max(0, toFill - solved) }
    }

    public var current: Current?
    /// Solved dailies of the last weeks (enough for the week strip, the month count and the streak).
    public var daily: [String: DailyResult]
    /// Levels that can be started now.
    public var open: [Level]

    public init(current: Current?, daily: [String: DailyResult], open: [Level]) {
        self.current = current
        self.daily = daily
        self.open = open
    }

    /// The snapshot of the app's state. Keeps the dailies from `since` (YYYY-MM-DD) on.
    public init(game: Game?, records: Records, since: String) {
        current = game.flatMap { $0.isOver ? nil : Current($0) }
        daily = records.daily.filter { $0.key >= since }
        open = Level.allCases.filter { Unlocks.isOpen($0, records.trophies) }
    }

    /// The daily of that day being played, if it is the game in progress.
    public func dailyInProgress(_ day: String) -> Current? {
        current.flatMap { $0.mode == .daily && $0.date == day ? $0 : nil }
    }

    /// Dailies solved in a row up to `today`, or up to yesterday while today's is still open.
    public func streak(today: Date, calendar cal: Calendar) -> Int {
        var day = today
        if daily[Self.key(day, cal)] == nil, let y = cal.date(byAdding: .day, value: -1, to: day) { day = y }
        var n = 0
        while daily[Self.key(day, cal)] != nil, let prev = cal.date(byAdding: .day, value: -1, to: day) {
            n += 1
            day = prev
        }
        return n
    }

    /// Dailies solved in the month of `today`, up to today, and the days so far.
    public func month(today: Date, calendar cal: Calendar) -> (solved: Int, days: Int) {
        let days = cal.component(.day, from: today)
        let prefix = String(Self.key(today, cal).prefix(8))
        return (daily.keys.filter { $0.hasPrefix(prefix) && $0 <= Self.key(today, cal) }.count, days)
    }

    /// "YYYY-MM-DD" of a day in that calendar, as DateKey in the app.
    public static func key(_ date: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    /// The App Group the app and its widgets share.
    public static let appGroup = "group.com.egenesio.sudoku"
    /// Its UserDefaults key.
    public static let key = "widget.snapshot"
    /// Settings > Appearance > Pure black, for the widgets' background in dark mode.
    public static let pureBlackKey = "widget.pureBlack"
}
