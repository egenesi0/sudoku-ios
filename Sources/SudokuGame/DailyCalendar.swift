// DailyCalendar.swift
// Day arithmetic on the "YYYY-MM-DD" keys of the solved dailies, in the Gregorian calendar
// whatever calendar the phone is set to: the longest run of consecutive days, and the months
// with every daily solved (the trophies).

import Foundation

public enum DailyCalendar {
    /// Days since 1970-01-01 for a "YYYY-MM-DD" key, nil if it isn't a real date.
    public static func dayNumber(_ key: String) -> Int? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]), (1...daysIn(year: p[0], month: p[1])).contains(p[2]) else {
            return nil
        }
        // days_from_civil (Howard Hinnant)
        let y = p[1] <= 2 ? p[0] - 1 : p[0]
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * ((p[1] + 9) % 12) + 2) / 5 + p[2] - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    public static func daysIn(year: Int, month: Int) -> Int {
        switch month {
        case 2: (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    /// The most dailies solved on consecutive days, ever.
    public static func longestRun(_ daily: [String: DailyResult]) -> Int {
        let days = daily.keys.compactMap(dayNumber).sorted()
        var best = 0, run = 0, previous = Int.min
        for d in days {
            run = d == previous + 1 ? run + 1 : 1
            best = max(best, run)
            previous = d
        }
        return best
    }

    /// Months ("YYYY-MM", newest first) with every daily solved.
    public static func completedMonths(_ daily: [String: DailyResult]) -> [String] {
        var solved: [String: Int] = [:]
        for key in daily.keys where dayNumber(key) != nil { solved[String(key.prefix(7)), default: 0] += 1 }
        return solved.filter { month, count in
            let p = month.split(separator: "-").compactMap { Int($0) }
            return p.count == 2 && count == daysIn(year: p[0], month: p[1])
        }
        .keys.sorted(by: >)
    }
}
