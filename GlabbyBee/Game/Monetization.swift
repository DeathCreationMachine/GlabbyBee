import AppTrackingTransparency
@preconcurrency import UnityAds
import StoreKit
import SwiftUI
import UIKit

/// All ad / IAP identifiers in one place (Unity Ads, iOS project from the Unity dashboard).
enum MonetizationConfig {
    static let unityGameID = "800494684"
    static let bannerPlacement = "Banner_iOS"
    static let interstitialPlacement = "Interstitial_iOS"
    /// Test ads: always in Debug; in other builds when Info.plist `AdsTestMode` is YES (set at build time from the
    /// ADS_TEST_MODE build setting, default NO) or when launched with `-adsTestMode YES`.
    /// Production ads in Release / TestFlight / App Store otherwise.
    #if DEBUG
    static let unityTestMode = true
    #else
    static var unityTestMode: Bool {
        if UserDefaults.standard.bool(forKey: "adsTestMode") { return true }
        let v = Bundle.main.object(forInfoDictionaryKey: "AdsTestMode")
        if let b = v as? Bool { return b }
        if let s = v as? String { return ["yes", "true", "1"].contains(s.lowercased()) }
        return false
    }
    #endif
    static let interstitialEveryNGameOvers = 3
    static let interstitialMinSeconds: TimeInterval = 90                      // frequency cap
    static let removeAdsID = "com.khalidsaif.glabbybee.removeads"
    static let continueID = "com.khalidsaif.glabbybee.continue"
}

// MARK: - StoreKit 2

@MainActor @Observable
final class Store {
    var noAds: Bool
    var removeAds: Product?
    var continueRun: Product?
    var busy = false
    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        noAds = UserDefaults.standard.bool(forKey: "noAds")
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates { await self?.handle(result) }
        }
        Task { await load(); await refreshEntitlements() }
    }

    func load() async {
        guard let products = try? await Product.products(for: [MonetizationConfig.removeAdsID, MonetizationConfig.continueID]) else { return }
        for p in products {
            if p.id == MonetizationConfig.removeAdsID { removeAds = p } else if p.id == MonetizationConfig.continueID { continueRun = p }
        }
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == MonetizationConfig.removeAdsID, t.revocationDate == nil { owned = true }
        }
        if owned != noAds { setNoAds(owned) }
    }

    private func setNoAds(_ on: Bool) {
        noAds = on
        UserDefaults.standard.set(on, forKey: "noAds")
    }

    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async {
        guard case .verified(let t) = result else { return }
        if t.productID == MonetizationConfig.removeAdsID { setNoAds(t.revocationDate == nil) }
        await t.finish()
    }

    /// Returns true when the purchase completed and was verified.
    func buy(_ product: Product?) async -> Bool {
        guard let product, !busy else { return false }
        busy = true; defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                guard case .verified(let t) = result else { return false }
                if t.productID == MonetizationConfig.removeAdsID { setNoAds(true) }
                await t.finish()
                return true
            default:
                return false
            }
        } catch {
            return false
        }
    }

    func restore() async {
        busy = true; defer { busy = false }
        try? await AppStore.sync()
        await refreshEntitlements()
    }
}

// MARK: - Unity Ads

/// Decides whether an interstitial may be shown, and guarantees the game is restored afterwards.
/// Pure logic (no Unity types) so it can be unit-tested with a simulated ad failure.
@MainActor
final class AdFlow {
    enum Outcome: Equatable { case completed, failed, timedOut, cancelled }
    static let showTimeout: Duration = .seconds(3)

    /// Called when an ad is about to cover the game (pause the scene / audio).
    var onWillShow: () -> Void = {}
    /// Called exactly once per ad attempt, whatever happened (unpause, remove overlays, preload next ad).
    var onRestore: (Outcome) -> Void = { _ in }
    var timeout: Duration = AdFlow.showTimeout
    private(set) var inFlight = false
    private(set) var started = false
    private var watchdog: Task<Void, Never>?

    /// Returns false (and does nothing) if an ad is already in flight.
    func begin() -> Bool {
        guard !inFlight else { return false }
        inFlight = true; started = false
        onWillShow()
        let limit = timeout
        watchdog = Task { [weak self] in
            try? await Task.sleep(for: limit)
            guard !Task.isCancelled else { return }
            // The ad never started within the timeout (no fill / blank ad view): give the game back.
            if let self, !self.started { self.finish(.timedOut) }
        }
        return true
    }

    func adStarted() { started = true; watchdog?.cancel() }
    func adCompleted() { finish(.completed) }
    func adFailed() { finish(.failed) }

    func finish(_ outcome: Outcome) {
        guard inFlight else { return }
        inFlight = false; started = false
        watchdog?.cancel(); watchdog = nil
        onRestore(outcome)
    }
}

@MainActor
final class Ads: NSObject, UADSInterstitialShowDelegate {
    static let shared = Ads()
    private(set) var started = false
    private(set) var ready = false
    private var interstitial: UADSInterstitialAd?
    private var loadingInterstitial = false
    private var gameOvers = 0
    private var lastShown = Date.distantPast
    var disabled = false
    let flow = AdFlow()

    /// The game scene to pause while an ad is up. Set by RootView / GameSession.
    weak var session: GameSession?

    override init() {
        super.init()
        flow.onWillShow = { [weak self] in self?.session?.scene?.pauseForAd() }
        flow.onRestore = { [weak self] outcome in
            guard let self else { return }
            if outcome != .completed { self.dismissStrayAdController() }   // Unity closes its own ad after a normal end
            self.session?.scene?.resumeAfterAd()
            self.session?.adFinished()
            self.loadInterstitial()    // preload the next one
        }
    }

    /// ATT prompt first (Unity: request ATT before initializing), then initialize the SDK. Safe to call more than once.
    func startIfNeeded() {
        guard !disabled, !started else { return }
        started = true
        ATTrackingManager.requestTrackingAuthorization { @Sendable status in
            let granted = status == .authorized
            DispatchQueue.main.async {
                MainActor.assumeIsolated { Ads.shared.initialize(consent: granted) }
            }
        }
    }

    private func initialize(consent: Bool) {
        let config = UADSInitializationConfigurationBuilder(gameId: MonetizationConfig.unityGameID)
            .with(testMode: MonetizationConfig.unityTestMode)
            .build()
        UnityAds.initialize(config) { @Sendable error in
            let failed = error != nil
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // Privacy signals go in after initialization, per Unity's docs: opt-in (GDPR / ATT) and opt-out (US state laws).
                    UnityAds.setUserConsent(consent)
                    UnityAds.setUserOptOut(!consent)
                    guard !failed else { return }
                    Ads.shared.ready = true
                    Ads.shared.loadInterstitial()
                    NotificationCenter.default.post(name: .adsReady, object: nil)
                }
            }
        }
    }

    /// Loads the next interstitial. A failed / no-fill load just leaves `interstitial` nil, so nothing is ever shown.
    func loadInterstitial() {
        guard !disabled, ready, interstitial == nil, !loadingInterstitial else { return }
        loadingInterstitial = true
        let config = UADSLoadConfigurationBuilder(placementId: MonetizationConfig.interstitialPlacement).build()
        UADSInterstitialAd.load(config) { @Sendable ad, error in
            let box = UncheckedBox(value: ad)  // the SDK calls back on the main thread
            let failed = error != nil
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    Ads.shared.loadingInterstitial = false
                    Ads.shared.interstitial = failed ? nil : box.value
                }
            }
        }
    }

    /// Called on every game over; shows an interstitial on every Nth one, respecting the time cap.
    /// Only ever shows an ad that is already loaded; otherwise the game over screen simply stays up.
    func gameOver(noAds: Bool) {
        guard !disabled, !noAds, ready else { return }
        gameOvers += 1
        guard gameOvers % MonetizationConfig.interstitialEveryNGameOvers == 0,
              Date().timeIntervalSince(lastShown) > MonetizationConfig.interstitialMinSeconds else { return }
        guard let ad = interstitial else { loadInterstitial(); return }          // not loaded -> skip, try to load for next time
        // The player may already have tapped Play / Menu during the 0.7 s delay: don't cover live gameplay.
        guard session == nil || session?.phase == .over else { return }
        guard UIApplication.shared.applicationState == .active, let top = Ads.topViewController() else { return }
        guard flow.begin() else { return }
        lastShown = Date()
        interstitial = nil
        ad.show(UADSShowConfigurationBuilder().with(viewController: top).build(), delegate: self)
    }

    /// Takes down anything Unity left covering the game: a presented ad controller, or an ad container it put
    /// straight into one of the app's windows. Only Unity's own views are touched, and only during an ad attempt.
    private func dismissStrayAdController() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            for window in scene.windows {
                Ads.removeUnityAdViews(in: window, screen: window.bounds.size)
                if let root = window.rootViewController { Ads.dismissUnityPresented(from: root) }
            }
        }
    }

    /// Called when the app becomes active and no ad attempt is in flight.
    func removeLeftoverAdViews() {
        guard !flow.inFlight else { return }
        dismissStrayAdController()
    }

    static func isUnityAd(_ obj: AnyObject) -> Bool {
        let name = NSStringFromClass(type(of: obj))
        return name.contains("UnityAds") && name.contains("WebViewContainer")
    }

    private static func removeUnityAdViews(in view: UIView, screen: CGSize) {
        for sub in view.subviews {
            // Only full-screen containers are interstitials; the 320x50 banner on the menu / game-over screen is kept.
            if isUnityAd(sub), sub.bounds.width >= screen.width * 0.9, sub.bounds.height >= screen.height * 0.9 {
                sub.removeFromSuperview()
            } else {
                removeUnityAdViews(in: sub, screen: screen)
            }
        }
    }

    private static func dismissUnityPresented(from vc: UIViewController) {
        guard let presented = vc.presentedViewController else { return }
        if isUnityAd(presented) {
            vc.dismiss(animated: false)
        } else {
            dismissUnityPresented(from: presented)
        }
    }

    nonisolated func showDidStart(_ unityAd: UADSInterstitialAd) {
        Task { @MainActor in Ads.shared.flow.adStarted() }
    }
    nonisolated func showDidClick(_ unityAd: UADSInterstitialAd) {}
    nonisolated func showDidComplete(_ unityAd: UADSInterstitialAd, with finishState: UADSShowFinishState) {
        Task { @MainActor in Ads.shared.flow.adCompleted() }   // covers both "completed" and "skipped"
    }
    nonisolated func showDidFail(_ unityAd: UADSInterstitialAd, error: any UnityAdsError) {
        Task { @MainActor in Ads.shared.flow.adFailed() }
    }

    /// Top-most presented view controller of the active window scene (main thread only).
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var vc = scene?.keyWindow?.rootViewController ?? scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let presented = vc?.presentedViewController, !presented.isBeingDismissed { vc = presented }
        return vc
    }
}

struct UncheckedBox<T>: @unchecked Sendable { let value: T }

extension Notification.Name { static let adsReady = Notification.Name("adsReady") }

/// Loads a 320x50 Unity banner with the SDK's current banner API. (The legacy UADSBannerView.load() in 4.22.0
/// throws NSInvalidArgumentException on a nil options argument and crashed the app at launch in build 3.)
@MainActor @Observable
final class BannerModel: NSObject, UADSBannerAdDelegate {
    var ad: UADSBannerAd?
    @ObservationIgnored private var loading = false

    func load() {
        guard !loading, ad == nil, Ads.shared.ready, !Ads.shared.disabled else { return }
        loading = true
        let config = UADSBannerLoadConfigurationBuilder(placementId: MonetizationConfig.bannerPlacement,
                                                        bannerSize: CGSize(width: 320, height: 50),
                                                        delegate: self).build()
        UADSBannerAd.load(config) { @Sendable loaded, _ in
            let box = UncheckedBox(value: loaded)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.loading = false
                    self.ad = box.value
                }
            }
        }
    }

    nonisolated func bannerImpression(_ banner: UADSBannerAd) {}
    nonisolated func bannerDidClick(_ banner: UADSBannerAd) {}
    nonisolated func bannerDidFailShow(_ banner: UADSBannerAd, error: any UnityAdsError) {}
}

struct BannerHost: UIViewRepresentable {
    let adView: UIView
    func makeUIView(context: Context) -> UIView {
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 50))
        adView.frame = container.bounds
        container.addSubview(adView)
        return container
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

/// Only used on the menu and game-over screens.
struct BannerSlot: View {
    let noAds: Bool
    @State private var ready = Ads.shared.ready
    @State private var model = BannerModel()
    var body: some View {
        Group {
            if !noAds, !Ads.shared.disabled, ready, let ad = model.ad {
                BannerHost(adView: ad.view).frame(width: 320, height: 50)
            }
        }
        .onAppear { if !noAds { model.load() } }
        .onReceive(NotificationCenter.default.publisher(for: .adsReady)) { _ in
            ready = true
            if !noAds { model.load() }
        }
    }
}
