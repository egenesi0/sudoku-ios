import Foundation

extension Calendar {
    /// The Gregorian calendar in the phone's time zone and language. Day keys, the daily
    /// puzzles and the daily calendar are Gregorian everywhere (web, Android), whatever
    /// calendar the iPhone is set to (Japanese, Buddhist, Hebrew…).
    static var gregorian: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = .current
        c.timeZone = .current
        return c
    }
}

extension FormatStyle where Self == Date.FormatStyle {
    /// Formats dates in the Gregorian calendar, so days and months match the daily calendar.
    static var gregorian: Date.FormatStyle { Date.FormatStyle(calendar: .gregorian) }
}

/// "YYYY-MM-DD" of a day in the player's time zone, in the Gregorian calendar, as the web
/// game's dateKey.
enum DateKey {
    static func string(for date: Date = .now, calendar: Calendar = .gregorian) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    static var today: String { string() }

    /// The day a "YYYY-MM-DD" key names (its start, in the phone's time zone).
    static func date(_ key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count >= 2 else { return nil }
        return Calendar.gregorian.date(from: DateComponents(year: p[0], month: p[1], day: p.count > 2 ? p[2] : 1))
    }
}
