import Foundation

/// "YYYY-MM-DD" of a day in the player's calendar and time zone, as the web game's dateKey.
enum DateKey {
    static func string(for date: Date = .now, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    static var today: String { string() }
}
