import Foundation
import UserNotifications

/// The daily reminder (mockup ios-13): once a day at the chosen time, only on days the daily
/// isn't solved yet. Local notifications for the next two weeks, scheduled again on launch,
/// when the app comes back, after a daily win and when the setting changes (as the Android
/// app's reminder in native/ui.js).
@MainActor
enum Reminders {
    static let enabledKey = "reminder.on"
    static let minutesKey = "reminder.time"
    static let defaultMinutes = 20 * 60 + 30
    private static let prefix = "daily-reminder-"
    private static let days = 14

    static var isOn: Bool { UserDefaults.standard.bool(forKey: enabledKey) }
    static var minutes: Int {
        UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes
    }

    /// Whether iOS lets Sudoku show notifications (nil: not asked yet).
    static func authorization() async -> Bool? {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        switch s.authorizationStatus {
        case .notDetermined: return nil
        case .denied: return false
        default: return true
        }
    }

    /// Asks iOS for permission (only the first time shows the system prompt).
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Replaces the scheduled reminders. `solved` = the days (YYYY-MM-DD) already solved.
    static func reschedule(solved: Set<String>) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard isOn, await authorization() == true else { return }

        let cal = Calendar.current
        let now = Date.now
        let m = minutes
        for k in 0..<days {
            guard let day = cal.date(byAdding: .day, value: k, to: cal.startOfDay(for: now)),
                  let at = cal.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: day),
                  at > now else { continue }
            let key = DateKey.string(for: day)
            if solved.contains(key) { continue }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Today's daily is waiting")
            content.body = String(localized: "A new puzzle every day. Keep your streak going.")
            content.sound = .default
            content.userInfo = ["url": "sudoku://daily"]
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: at)
            let request = UNNotificationRequest(identifier: prefix + key, content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            try? await center.add(request)
        }
    }

    static func timeText(_ minutes: Int) -> String {
        let d = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        return d.formatted(date: .omitted, time: .shortened)
    }
}
