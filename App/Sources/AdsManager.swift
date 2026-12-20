import GoogleMobileAds
import UIKit
import UserMessagingPlatform

/// Optional rewarded videos (AdMob), as in the Android app: a video for an extra hint once the
/// free ones are used up, and one to carry on after the third mistake. Nothing else shows ads.
///
/// - Consent: once How to play is out of the way, Google's consent form (UMP) is shown where the
///   rules ask for it (the EEA and the UK). Ads are only set up and requested once UMP says they
///   can be (`canRequestAds`). Settings shows "Ad privacy choices" where UMP asks for a way to
///   change that choice (`privacyOptionsRequired`); the privacy policy points there.
/// - Non-personalized ads only (npa=1), no App Tracking Transparency prompt.
/// - One video is loaded when a game first gets near needing one (`prepare`), shown when the
///   player asks for it (`show`), and the next one is loaded right after.
@MainActor
@Observable
final class AdsManager: NSObject, FullScreenContentDelegate {
    static let shared = AdsManager()

    /// What a video is watched for.
    enum Reward {
        case hint, `continue`
    }

    #if DEBUG
    /// Google's test rewarded unit.
    static let unitID = "ca-app-pub-3940256099942544/1712485313"
    #else
    static let unitID = "ca-app-pub-4705354204125790/5150723937"
    #endif

    /// UMP allows ads (consent given, or not needed here).
    private(set) var canRequestAds = false
    /// UMP asks for a way to change the consent choice: the Settings row shows.
    private(set) var privacyOptionsRequired = false
    /// A video is loaded and can be offered.
    private(set) var isReady = false
    /// A video is on screen.
    private(set) var isShowing = false

    @ObservationIgnored private var started = false
    @ObservationIgnored private var sdkStarted = false
    @ObservationIgnored private var ad: RewardedAd?
    @ObservationIgnored private var loadedAt = Date.distantPast
    @ObservationIgnored private var loading = false
    @ObservationIgnored private var failedAt = Date.distantPast
    @ObservationIgnored private var presenting: RewardedAd?
    @ObservationIgnored private var earned = false
    @ObservationIgnored private var finish: CheckedContinuation<Bool, Never>?

    /// A loaded video expires after an hour: older ones are dropped and loaded again.
    private static let maxAge: TimeInterval = 55 * 60
    /// After a failed load, the next try waits this long.
    private static let retryAfter: TimeInterval = 30

    // MARK: Consent

    /// Asks UMP for the consent status and shows its form where it's required. Call once the
    /// first screen is up; nothing waits for it.
    func start() {
        guard !started else { return }
        started = true
        Task {
            await Self.updateConsentInfo()
            // the choice made in an earlier session can be used straight away
            refresh()
            do {
                try await ConsentForm.loadAndPresentIfRequired(from: Self.topController())
            } catch {
                // no form (offline, not set up): go on with what UMP knows
            }
            refresh()
        }
    }

    /// "Ad privacy choices" in Settings: Google's privacy options form.
    func presentPrivacyOptions() async {
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: Self.topController())
        } catch {
            // no form to show right now
        }
        refresh()
    }

    private static func updateConsentInfo() async {
        let parameters = RequestParameters()
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { @Sendable _ in
                done.resume()
            }
        }
    }

    private func refresh() {
        let info = ConsentInformation.shared
        privacyOptionsRequired = info.privacyOptionsRequirementStatus == .required
        canRequestAds = info.canRequestAds
        if canRequestAds {
            if !sdkStarted {
                sdkStarted = true
                MobileAds.shared.start(completionHandler: nil)
            }
        } else {
            // consent withdrawn: no more videos
            ad = nil
            isReady = false
        }
    }

    // MARK: Videos

    /// Loads a video if none is loaded or loading. Cheap to call often.
    func prepare() {
        guard canRequestAds, !loading, !isShowing else { return }
        if ad != nil {
            guard Date.now.timeIntervalSince(loadedAt) > Self.maxAge else { return }
            ad = nil
            isReady = false
        }
        guard Date.now.timeIntervalSince(failedAt) > Self.retryAfter else { return }
        loading = true
        Task {
            let request = Request()
            let extras = Extras()
            extras.additionalParameters = ["npa": "1"]
            request.register(extras)
            do {
                let loaded = try await RewardedAd.load(with: Self.unitID, request: request)
                if canRequestAds {
                    ad = loaded
                    loadedAt = .now
                    isReady = true
                }
            } catch {
                failedAt = .now
            }
            loading = false
        }
    }

    /// Shows the loaded video. True only when the player watched it to the reward.
    func show(_ reward: Reward) async -> Bool {
        guard let ad, !isShowing, Date.now.timeIntervalSince(loadedAt) < Self.maxAge,
              let root = Self.topController() else {
            prepare()
            return false
        }
        // a video plays once
        self.ad = nil
        isReady = false
        do {
            try ad.canPresent(from: root)
        } catch {
            prepare()
            return false
        }
        isShowing = true
        earned = false
        presenting = ad
        ad.fullScreenContentDelegate = self
        let watched = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            finish = done
            ad.present(from: root) { [weak self] in
                self?.earned = true
            }
        }
        presenting = nil
        isShowing = false
        prepare()
        return watched
    }

    /// Shows a video once one is loaded, waiting up to `wait` for it to load first (the player
    /// has just said yes to watching one). True only when it was watched to the reward.
    func show(_ reward: Reward, waitingUpTo wait: Duration) async -> Bool {
        if !isReady {
            prepare()
            let end = ContinuousClock.now + wait
            while !isReady, canRequestAds, ContinuousClock.now < end {
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        return await show(reward)
    }

    private func finished(_ watched: Bool) {
        finish?.resume(returning: watched)
        finish = nil
    }

    // MARK: FullScreenContentDelegate

    func adDidDismissFullScreenContent(_ ad: any FullScreenPresentingAd) {
        finished(earned)
    }

    func ad(_ ad: any FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: any Error) {
        finished(false)
    }

    // MARK: Presenting

    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
