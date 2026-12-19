import Foundation

/// Brings over what the Capacitor 1.x app saved. 2.0 has the same bundle ID, so the update keeps
/// 1.x's UserDefaults: @capacitor/preferences stored every web key under "CapacitorStorage.".
/// Runs once; data 2.0 already has is never overwritten.
@MainActor
enum Migration {
    static let doneKey = "migrated.1x"
    private static let prefix = "CapacitorStorage."
    private static let names = ["settings", "stats", "history", "daily", "game"]

    static func run(_ d: UserDefaults) {
        guard !d.bool(forKey: doneKey) else { return }
        defer { d.set(true, forKey: doneKey) }
        func old(_ key: String) -> String? { d.string(forKey: prefix + key) }

        // the game's data: same JSON as 2.0's sudoku:* keys
        for name in names {
            let key = "sudoku:" + name
            if d.object(forKey: key) == nil, let v = old(key) { d.set(v, forKey: key) }
        }
        // theme: light / dark / missing (= system)
        if d.object(forKey: "appearance") == nil, let t = old("theme"), t == "light" || t == "dark" {
            d.set(t, forKey: "appearance")
        }
        // someone who played 1.x has seen how to play
        if old("native:onboarded") == "1" || old("sudoku:history") != nil || old("sudoku:game") != nil {
            d.set(true, forKey: "onboarded")
        }
        // the daily reminder: on in 1.x once asked, unless turned off; default time 19:00
        if d.object(forKey: Reminders.enabledKey) == nil, old("native:notif-asked") != nil {
            let on = old("native:notif-daily") != "0"
            d.set(on, forKey: Reminders.enabledKey)
            if on {
                let h = old("native:notif-hour").flatMap(Int.init).flatMap { (0..<24).contains($0) ? $0 : nil } ?? 19
                let m = old("native:notif-minute").flatMap(Int.init).flatMap { (0..<60).contains($0) ? $0 : nil } ?? 0
                d.set(h * 60 + m, forKey: Reminders.minutesKey)
            }
        }
    }
}
