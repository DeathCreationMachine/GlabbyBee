import AppTrackingTransparency
@preconcurrency import Appodeal
import StoreKit
import SwiftUI
import UIKit

/// All ad / IAP identifiers in one place. Ads are served by Appodeal (mediation SDK, iOS app from the Appodeal dashboard).
enum MonetizationConfig {
    /// Appodeal App Key. Injected at build time from the `APPODEAL_APP_KEY` build setting (GitHub secret in
    /// testflight.yml) through Info.plist. Empty = ads off: the game runs normally, the SDK is never started.
    static let appodealAppKey: String = cleanKey(Bundle.main.object(forInfoDictionaryKey: "AppodealAppKey") as? String)
    static var adsConfigured: Bool { !appodealAppKey.isEmpty }
    /// Test ads: always in Debug; in other builds only when launched with `-adsTestMode YES`.
    /// Production ads in Release / TestFlight / App Store otherwise.
    #if DEBUG
    static let adsTestMode = true
    #else
    static var adsTestMode: Bool { UserDefaults.standard.bool(forKey: "adsTestMode") }
    #endif
    static let interstitialEveryNGameOvers = 3
    static let interstitialMinSeconds: TimeInterval = 90                      // frequency cap
    static let removeAdsID = "com.khalidsaif.glabbybee.removeads"
    static let continueID = "com.khalidsaif.glabbybee.continue"

    /// Empty strings and unexpanded build settings (`$(APPODEAL_APP_KEY)`) count as "not configured".
    static func cleanKey(_ raw: String?) -> String {
        guard let s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty, !s.hasPrefix("$(") else { return "" }
        return s
    }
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
// MARK: - Ad flow

/// Decides whether an interstitial may be shown, and guarantees the game is restored afterwards.
/// Pure logic (no ad SDK types) so it can be unit-tested with a simulated ad failure.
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


// MARK: - Appodeal

@MainActor
final class Ads: NSObject, AppodealInitializationDelegate, AppodealInterstitialDelegate {
    static let shared = Ads()
    private(set) var started = false
    private(set) var ready = false
    private var gameOvers = 0
    private var lastShown = Date.distantPast
    var disabled = false
    let flow = AdFlow()

    /// The game scene to pause while an ad is up. Set by RootView / GameSession.
    weak var session: GameSession?

    override init() {
        super.init()
        flow.onWillShow = { [weak self] in self?.session?.scene?.pauseForAd() }
        flow.onRestore = { [weak self] _ in
            guard let self else { return }
            self.session?.scene?.resumeAfterAd()
            self.session?.adFinished()
            // Appodeal autocaches the next interstitial by itself.
        }
    }

    /// ATT prompt first, then initialize Appodeal. No-op without an App Key, in UI-test scenarios, or after the
    /// first call, so the game always runs normally when ads are not configured.
    func startIfNeeded() {
        guard !disabled, !started, MonetizationConfig.adsConfigured else { return }
        started = true
        ATTrackingManager.requestTrackingAuthorization { @Sendable _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { Ads.shared.initializeSDK() }
            }
        }
    }

    private func initializeSDK() {
        Appodeal.setTestingEnabled(MonetizationConfig.adsTestMode)
        Appodeal.setInitializationDelegate(self)
        Appodeal.setInterstitialDelegate(self)
        Appodeal.setAutocache(true, types: .interstitial)
        Appodeal.initialize(withApiKey: MonetizationConfig.appodealAppKey, types: [.interstitial, .banner])
    }

    private func didInitialize() {
        guard !ready else { return }
        ready = true
        NotificationCenter.default.post(name: .adsReady, object: nil)
    }

    /// Called on every game over; shows an interstitial on every Nth one, respecting the time cap.
    /// Only ever shows an ad that is already cached; otherwise the game over screen simply stays up.
    func gameOver(noAds: Bool) {
        guard !disabled, !noAds, ready else { return }
        gameOvers += 1
        guard gameOvers % MonetizationConfig.interstitialEveryNGameOvers == 0,
              Date().timeIntervalSince(lastShown) > MonetizationConfig.interstitialMinSeconds else { return }
        guard Appodeal.isReadyForShow(with: .interstitial) else { return }        // not cached -> skip this time
        // The player may already have tapped Play / Menu during the 0.7 s delay: don't cover live gameplay.
        guard session == nil || session?.phase == .over else { return }
        guard UIApplication.shared.applicationState == .active, let top = Ads.topViewController() else { return }
        guard flow.begin() else { return }
        lastShown = Date()
        if !Appodeal.showAd(.interstitial, rootViewController: top) { flow.adFailed() }
    }

    // MARK: AppodealInitializationDelegate
    nonisolated func appodealSDKDidInitialize() {
        Task { @MainActor in Ads.shared.didInitialize() }
    }

    // MARK: AppodealInterstitialDelegate
    nonisolated func interstitialWillPresent() {
        Task { @MainActor in Ads.shared.flow.adStarted() }
    }
    nonisolated func interstitialDidDismiss() {
        Task { @MainActor in Ads.shared.flow.adCompleted() }
    }
    nonisolated func interstitialDidFailToPresent() {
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

extension Notification.Name { static let adsReady = Notification.Name("adsReady") }

/// A 320x50 Appodeal banner (APDBannerView, custom placement). Only shown once an ad has actually loaded,
/// so a no-fill never leaves an empty or black box on screen.
@MainActor @Observable
final class BannerModel: NSObject, APDBannerViewDelegate {
    var loaded = false
    @ObservationIgnored private(set) var view: APDBannerView?

    func load() {
        guard view == nil, Ads.shared.ready, !Ads.shared.disabled, let root = Ads.topViewController() else { return }
        let banner = APDBannerView(size: kAppodealUnitSize_320x50, rootViewController: root)
        banner.usesSmartSizing = false
        banner.frame = CGRect(x: 0, y: 0, width: 320, height: 50)
        banner.delegate = self
        view = banner
        banner.loadAd()
    }

    nonisolated func bannerViewDidLoadAd(_ bannerView: APDBannerView, isPrecache precache: Bool) {
        Task { @MainActor in self.loaded = true }
    }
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
    @State private var model = BannerModel()
    var body: some View {
        Group {
            if !noAds, !Ads.shared.disabled, model.loaded, let ad = model.view {
                BannerHost(adView: ad).frame(width: 320, height: 50)
            }
        }
        .onAppear { if !noAds { model.load() } }
        .onReceive(NotificationCenter.default.publisher(for: .adsReady)) { _ in
            if !noAds { model.load() }
        }
    }
}
