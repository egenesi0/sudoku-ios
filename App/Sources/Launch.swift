import Foundation
import SudokuEngine
import SudokuGame

/// Launch arguments used by CI to open the app on a given screen for screenshots
/// (scripts/screenshots.sh). With any of them, the app uses a throwaway store.
///   -screen home|play|hint|win|over|continue|videohint|daily|me|stats|trophies|settings|tips|onboarding|unlock|widgets   -level easy…extreme   -seed 42   -demoMoves 12
///   -obPage 0…3 (with -screen onboarding), -obWalk 1 to get there from page 1 with Next, as a person would
enum Launch {
    static let arguments = ProcessInfo.processInfo.arguments

    static func value(_ name: String) -> String? {
        guard let i = arguments.firstIndex(of: "-" + name), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }

    static var screen: String? { value("screen") }
    static var isScreenshot: Bool { screen != nil }
    static var level: Level { value("level").flatMap(Level.init(rawValue:)) ?? .medium }
    static var seed: UInt32 { value("seed").flatMap { UInt32($0) } ?? 7 }
    static var demoMoves: Int { value("demoMoves").flatMap { Int($0) } ?? 0 }
    /// How to play opens on this page (0-3) with -screen onboarding.
    static var onboardingPage: Int { value("obPage").flatMap { Int($0) }.map { min(max($0, 0), 3) } ?? 0 }
    /// How to play opens on the first page and steps to -obPage, to check the motion between pages.
    static var onboardingWalk: Bool { value("obWalk") == "1" }

    /// A fresh store for each screenshot run.
    static var screenshotDefaults: UserDefaults {
        let d = UserDefaults(suiteName: "screenshots")!
        d.removePersistentDomain(forName: "screenshots")
        return d
    }

    @MainActor
    static func apply(to router: Router) {
        guard let screen else { return }
        switch screen {
        case "home":
            if demoMoves > 0 {
                router.newGame(level, seed: seed)
                router.session?.demoFill(demoMoves)
                router.session?.setVisible(false)
                router.closeGame()
            }
        case "play", "hint", "win", "over", "continue", "videohint":
            router.newGame(level, seed: seed)
            guard let s = router.session else { return }
            s.demoFill(demoMoves)
            // the ad popups show as if videos were allowed; game over goes straight to its screen
            if screen == "over" { s.adsOverride = false }
            if screen == "continue" || screen == "videohint" { s.adsOverride = true }
            if screen == "hint" { s.askHint() }
            if screen == "videohint" { s.demoUseHints(); s.askHint() }
            if screen == "win" { s.demoFinish() }
            if screen == "over" || screen == "continue" { s.demoLose() }
        case "onboarding":
            router.showOnboarding = true
        case "daily":
            router.app.demoRecords(level: level)
            router.tab = .daily
        case "me", "stats", "trophies":
            router.app.demoRecords(level: level)
            router.app.records.trophies["hard"] = "2026-12-02"
            UserDefaults.standard.set(level.rawValue, forKey: "me.level")
            router.tab = .me
            if screen == "stats" { router.mePath = [.stats] }
            if screen == "trophies" { router.mePath = [.trophies] }
        case "unlock":
            router.app.unlocked = [.expert]
        case "tips":
            router.tab = .me
        case "settings":
            router.tab = .me
            router.mePath = [.settings]
        default:
            break
        }
    }
}
