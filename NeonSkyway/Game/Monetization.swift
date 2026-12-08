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
    #if DEBUG
    static let unityTestMode = true     // test ads in Debug only
    #else
    static let unityTestMode = false    // production ads in Release / TestFlight / App Store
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

@MainActor
final class Ads: NSObject, UADSInterstitialShowDelegate {
    static let shared = Ads()
    private(set) var started = false
    private(set) var ready = false
    private var interstitial: UADSInterstitialAd?
    private var gameOvers = 0
    private var lastShown = Date.distantPast
    var disabled = false

    /// ATT prompt first (Unity: request ATT before initializing), then initialize the SDK. Safe to call more than once.
    func startIfNeeded() {
        guard !disabled, !started else { return }
        started = true
        ATTrackingManager.requestTrackingAuthorization { status in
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
        UnityAds.initialize(config) { error in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // Privacy signals go in after initialization, per Unity's docs: opt-in (GDPR / ATT) and opt-out (US state laws).
                    UnityAds.setUserConsent(consent)
                    UnityAds.setUserOptOut(!consent)
                    guard error == nil else { return }
                    Ads.shared.ready = true
                    Ads.shared.loadInterstitial()
                    NotificationCenter.default.post(name: .adsReady, object: nil)
                }
            }
        }
    }

    func loadInterstitial() {
        guard !disabled, ready else { return }
        let config = UADSLoadConfigurationBuilder(placementId: MonetizationConfig.interstitialPlacement).build()
        UADSInterstitialAd.load(config) { ad, _ in
            let box = UncheckedBox(value: ad)  // the SDK calls back on the main thread
            MainActor.assumeIsolated { Ads.shared.interstitial = box.value }
        }
    }

    /// Called on every game over; shows an interstitial on every Nth one, respecting the time cap.
    func gameOver(noAds: Bool) {
        guard !disabled, !noAds else { return }
        gameOvers += 1
        guard gameOvers % MonetizationConfig.interstitialEveryNGameOvers == 0,
              Date().timeIntervalSince(lastShown) > MonetizationConfig.interstitialMinSeconds,
              let ad = interstitial, let root = Ads.rootViewController() else { return }
        lastShown = Date()
        interstitial = nil
        ad.show(UADSShowConfigurationBuilder().with(viewController: root).build(), delegate: self)
    }

    nonisolated func showDidStart(_ unityAd: UADSInterstitialAd) {}
    nonisolated func showDidClick(_ unityAd: UADSInterstitialAd) {}
    nonisolated func showDidComplete(_ unityAd: UADSInterstitialAd, with finishState: UADSShowFinishState) {
        Task { @MainActor in Ads.shared.loadInterstitial() }
    }
    nonisolated func showDidFail(_ unityAd: UADSInterstitialAd, error: any UnityAdsError) {
        Task { @MainActor in Ads.shared.loadInterstitial() }
    }

    static func rootViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var vc = scene?.keyWindow?.rootViewController
        while let presented = vc?.presentedViewController { vc = presented }
        return vc
    }
}

struct UncheckedBox<T>: @unchecked Sendable { let value: T }

extension Notification.Name { static let adsReady = Notification.Name("adsReady") }

/// Standard 320x50 Unity banner. Only shown on the menu and game-over screens.
struct BannerAdView: UIViewRepresentable {
    func makeUIView(context: Context) -> UADSBannerView {
        let banner = UADSBannerView(placementId: MonetizationConfig.bannerPlacement, size: CGSize(width: 320, height: 50))
        banner.load()
        return banner
    }
    func updateUIView(_ uiView: UADSBannerView, context: Context) {}
}

struct BannerSlot: View {
    let noAds: Bool
    @State private var ready = Ads.shared.ready
    var body: some View {
        Group {
            if !noAds, !Ads.shared.disabled, ready {
                BannerAdView().frame(width: 320, height: 50)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .adsReady)) { _ in ready = true }
    }
}
