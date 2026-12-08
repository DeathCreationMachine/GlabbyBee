import XCTest
import UIKit
@testable import NeonSkyway

/// Simulated ad failures: the game must always be restored, and never stay blocked.
@MainActor
final class AdFlowTests: XCTestCase {
    private func makeFlow(timeout: Duration = .milliseconds(150)) -> (AdFlow, Counter) {
        let c = Counter()
        let f = AdFlow()
        f.timeout = timeout
        f.onWillShow = { c.paused += 1 }
        f.onRestore = { c.restored.append($0) }
        return (f, c)
    }
    final class Counter { var paused = 0; var restored: [AdFlow.Outcome] = [] }

    func testShowFailureRestoresImmediately() {
        let (f, c) = makeFlow()
        XCTAssertTrue(f.begin())
        f.adFailed()
        XCTAssertEqual(c.paused, 1)
        XCTAssertEqual(c.restored, [.failed])
        XCTAssertFalse(f.inFlight)
    }

    func testNoFillBlankAdTimesOutAndRestores() async {
        let (f, c) = makeFlow()
        XCTAssertTrue(f.begin())            // Unity never calls back: blank black ad
        try? await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(c.restored, [.timedOut])
        XCTAssertFalse(f.inFlight)
    }

    func testStartedAdDoesNotTimeOutAndCompleteRestoresOnce() async {
        let (f, c) = makeFlow()
        XCTAssertTrue(f.begin())
        f.adStarted()
        try? await Task.sleep(for: .milliseconds(400))
        XCTAssertTrue(c.restored.isEmpty)
        f.adCompleted(); f.adCompleted(); f.adFailed()   // duplicate callbacks are ignored
        XCTAssertEqual(c.restored, [.completed])
    }

    func testSecondShowBlockedWhileInFlightThenAllowed() {
        let (f, c) = makeFlow()
        XCTAssertTrue(f.begin())
        XCTAssertFalse(f.begin())
        f.adFailed()
        XCTAssertTrue(f.begin())
        XCTAssertEqual(c.paused, 2)
    }

    func testGameOverNeverShowsWhenNothingLoaded() {
        Ads.shared.disabled = false
        Ads.shared.gameOver(noAds: false)   // SDK not initialised / nothing loaded: must be a no-op
        XCTAssertFalse(Ads.shared.flow.inFlight)
    }
}

@MainActor
final class UnityAdViewCleanupTests: XCTestCase {
    func testOnlyUnityAdContainersAreRecognised() {
        XCTAssertFalse(Ads.isUnityAd(UIView()))
        XCTAssertFalse(Ads.isUnityAd(UIViewController()))
    }
}
