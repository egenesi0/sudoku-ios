import GameKit
import SudokuGame
import UIKit

/// Game Center: the player is signed in once How to play is out of the way, the records become
/// leaderboard scores and achievement progress (SudokuGame/GameCenterGoals.swift) that are sent
/// at sign-in and after every win, and the Me list opens the Game Overlay on the leaderboards or
/// the achievements. The IDs must exist in App Store Connect; until they do, sending fails quietly.
@MainActor
@Observable
final class GameCenter {
    static let shared = GameCenter()

    /// Signed in to Game Center.
    private(set) var signedIn = false
    /// Achievements completed, as Game Center has them (nil until it has said).
    private(set) var completed: Int?

    @ObservationIgnored private var started = false
    @ObservationIgnored private var records: @MainActor () -> Records = { Records() }
    /// Achievement progress Game Center already has, so only progress is sent and each banner
    /// shows once. Nil until loaded.
    @ObservationIgnored private var known: [String: Double]?
    /// Leaderboard scores sent since sign-in.
    @ObservationIgnored private var sent: [String: Int] = [:]

    /// Signs the player in. GameKit shows its own sign-in screen when needed, and calls back again
    /// whenever the player signs in or out.
    func start(records: @escaping @MainActor () -> Records) {
        guard !started else { return }
        started = true
        self.records = records
        GKLocalPlayer.local.authenticateHandler = { @Sendable viewController, _ in
            Task { @MainActor in GameCenter.shared.authenticated(viewController) }
        }
    }

    private func authenticated(_ viewController: UIViewController?) {
        if let viewController {
            Self.topController()?.present(viewController, animated: true)
            return
        }
        signedIn = GKLocalPlayer.local.isAuthenticated
        known = nil
        sent = [:]
        completed = nil
        // catch up with everything played before (1.x, other devices, offline), without banners
        if signedIn { send(records(), won: nil) }
    }

    /// A game was won: send the new best time, the daily streak and achievement progress.
    func report(win game: Game, records: Records) {
        send(records, won: game)
    }

    enum Page {
        case leaderboards, achievements
    }

    /// Opens the Game Overlay on the leaderboards or the achievements.
    func open(_ page: Page) {
        // iOS 26 doesn't always call the handler, so nothing waits for it
        GKAccessPoint.shared.trigger(state: page == .leaderboards ? .leaderboards : .achievements) {}
    }

    // MARK: Sending

    private func send(_ records: Records, won game: Game?) {
        guard signedIn else { return }
        var goals = GameCenterGoals.progress(records)
        if let game {
            for id in GameCenterGoals.earned(by: game) { goals[id] = 100 }
        }
        let progress = goals
        let scores = GameCenterGoals.scores(records).filter { sent[$0.key] != $0.value }
        let banners = game != nil
        Task {
            if known == nil { known = await Self.loadProgress() }
            let have = known ?? [:]
            let ahead = progress.filter { $0.value > (have[$0.key] ?? 0) }
            // a banner only for an achievement completed just now, when Game Center's copy is known
            let bannerIDs = banners && known != nil ? Set(ahead.filter { $0.value >= 100 }.keys) : []
            if !ahead.isEmpty, await Self.report(ahead, banners: bannerIDs), known != nil {
                known?.merge(ahead) { max($0, $1) }
            }
            if let known {
                completed = GameCenterGoals.achievements.filter { (known[$0] ?? 0) >= 100 }.count
            }
            for (id, value) in scores {
                if await Self.submit(value, to: id) { sent[id] = value }
            }
        }
    }

    private nonisolated static func loadProgress() async -> [String: Double]? {
        guard let list = try? await GKAchievement.loadAchievements() else { return nil }
        var progress: [String: Double] = [:]
        for a in list {
            let id: String? = a.identifier
            if let id { progress[id] = max(progress[id] ?? 0, a.percentComplete) }
        }
        return progress
    }

    private nonisolated static func report(_ progress: [String: Double], banners: Set<String>) async -> Bool {
        let list = progress.map { id, percent in
            let a = GKAchievement(identifier: id)
            a.percentComplete = percent
            a.showsCompletionBanner = banners.contains(id)
            return a
        }
        do {
            try await GKAchievement.report(list)
            return true
        } catch {
            return false
        }
    }

    private nonisolated static func submit(_ score: Int, to leaderboard: String) async -> Bool {
        do {
            try await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [leaderboard])
            return true
        } catch {
            return false
        }
    }

    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
