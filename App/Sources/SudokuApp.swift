import SwiftUI
import UIKit
import UserNotifications

@main
struct SudokuApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Opens the reminder's link (sudoku://daily) when its notification is tapped, and hands
/// Home Screen quick actions to the scene delegate.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        QuickActions.update(resumable: false)
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let s = response.notification.request.content.userInfo["url"] as? String, let url = URL(string: s) else { return }
        await MainActor.run { _ = UIApplication.shared.open(url) }
    }
}

/// Quick actions arrive here: at launch in the connection options, later through performActionFor.
final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem { QuickActions.shared.pending = URL(string: item.type) }
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem) async -> Bool {
        QuickActions.shared.pending = URL(string: shortcutItem.type)
        return true
    }
}

/// Home Screen quick actions (long press on the icon). Each item's type is a sudoku:// link
/// that Router.handle opens, like the 1.x Android launcher shortcuts.
@MainActor
@Observable
final class QuickActions {
    static let shared = QuickActions()
    var pending: URL?

    /// Continue only shows while a game is in progress.
    static func update(resumable: Bool) {
        var items = [
            UIApplicationShortcutItem(type: "sudoku://daily", localizedTitle: String(localized: "Daily challenge"),
                                      localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: "calendar")),
            UIApplicationShortcutItem(type: "sudoku://new?level=random", localizedTitle: String(localized: "New game"),
                                      localizedSubtitle: String(localized: "Random level"),
                                      icon: UIApplicationShortcutIcon(systemImageName: "plus")),
        ]
        if resumable {
            items.insert(UIApplicationShortcutItem(type: "sudoku://continue", localizedTitle: String(localized: "Continue"),
                                                   localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: "play.fill")),
                         at: 0)
        }
        UIApplication.shared.shortcutItems = items
    }
}
