import AppTrackingTransparency
@preconcurrency import GoogleMobileAds
@preconcurrency import UserMessagingPlatform
import StoreKit
import SwiftUI
import UIKit

/// All ad / IAP identifiers in one place. Swap the TEST AdMob IDs for Khalid's real ones before release
/// (the app ID also lives in project.yml as GAD_APP_ID, which feeds Info.plist GADApplicationIdentifier).
enum MonetizationConfig {
    // Google's official sample/test IDs: https://developers.google.com/admob/ios/test-ads
    static let bannerUnitID = "ca-app-pub-3940256099942544/2435281174"        // adaptive banner (test)
    static let interstitialUnitID = "ca-app-pub-3940256099942544/4411468910"  // interstitial (test)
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

// MARK: - AdMob

@MainActor
final class Ads: NSObject, FullScreenContentDelegate {
    static let shared = Ads()
    private(set) var started = false
    private var interstitial: InterstitialAd?
    private var gameOvers = 0
    private var lastShown = Date.distantPast
    var disabled = false

    /// UMP consent → ATT prompt → start the SDK. Safe to call more than once.
    func startIfNeeded() {
        guard !disabled, !started else { return }
        started = true
        let info = ConsentInformation.shared
        info.requestConsentInfoUpdate(with: RequestParameters()) { _ in
            MainActor.assumeIsolated {
                ConsentForm.loadAndPresentIfRequired(from: Ads.rootViewController()) { _ in
                    MainActor.assumeIsolated { Ads.shared.afterConsent() }
                }
            }
        }
    }

    private func afterConsent() {
        ATTrackingManager.requestTrackingAuthorization { _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard ConsentInformation.shared.canRequestAds else { return }
                    MobileAds.shared.start(completionHandler: nil)
                    Ads.shared.loadInterstitial()
                    NotificationCenter.default.post(name: .adsReady, object: nil)
                }
            }
        }
    }

    func loadInterstitial() {
        guard !disabled, ConsentInformation.shared.canRequestAds else { return }
        InterstitialAd.load(with: MonetizationConfig.interstitialUnitID, request: Request()) { ad, _ in
            let box = UncheckedBox(value: ad)  // the SDK calls back on the main thread
            MainActor.assumeIsolated {
                Ads.shared.interstitial = box.value
                box.value?.fullScreenContentDelegate = Ads.shared
            }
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
        ad.present(from: root)
    }

    nonisolated func adDidDismissFullScreenContent(_ ad: any FullScreenPresentingAd) {
        Task { @MainActor in Ads.shared.interstitial = nil; Ads.shared.loadInterstitial() }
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

/// Anchored adaptive banner. Only shown on the menu and game-over screens.
struct BannerAdView: UIViewRepresentable {
    let width: CGFloat
    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: currentOrientationAnchoredAdaptiveBanner(width: width))
        banner.adUnitID = MonetizationConfig.bannerUnitID
        banner.rootViewController = Ads.rootViewController()
        banner.load(Request())
        return banner
    }
    func updateUIView(_ uiView: BannerView, context: Context) {}
}

struct BannerSlot: View {
    let noAds: Bool
    @State private var ready = Ads.shared.started && ConsentInformation.shared.canRequestAds
    var body: some View {
        Group {
            if !noAds, !Ads.shared.disabled, ready {
                GeometryReader { geo in BannerAdView(width: geo.size.width) }.frame(height: 60)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .adsReady)) { _ in ready = true }
    }
}
