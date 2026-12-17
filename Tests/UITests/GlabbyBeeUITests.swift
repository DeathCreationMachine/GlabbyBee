import XCTest

final class GlabbyBeeUITests: XCTestCase {
    @MainActor
    private func launch(_ scenario: String?, language: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language == "ar" ? "ar_SA" : "en_US"]
        if let scenario { app.launchArguments += ["-ui-scenario", scenario] }
        app.launch()
        return app
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testCaptureScreenshots() {
        continueAfterFailure = true
        for language in ["en", "ar"] {
            let p = "v1_\(language)_"
            let shots: [(String, String, UInt32, String)] = [
                ("menu", "logo", 2, "01_menu"),
                ("play", "hudScore", 7, "02_gameplay"),
                ("boost", "hudScore", 5, "03_boost"),
                ("over", "gameOverCard", 3, "04_game_over"),
                ("hive", "hiveGrid", 2, "05_hive"),
            ]
            for (scenario, key, wait, name) in shots {
                let app = launch(scenario, language: language)
                XCTAssertTrue(element(app, key).waitForExistence(timeout: 25), "\(key) missing in \(name)")
                sleep(wait)
                capture(app, p + name)
                if app.state == .runningForeground || app.state == .runningBackground { app.terminate() }
            }
        }
    }

    @MainActor
    func testTapToPlayThenFly() {
        let app = launch("tap", language: "en")
        let play = element(app, "playButton")
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        play.tap()
        XCTAssertTrue(element(app, "hudScore").waitForExistence(timeout: 10))
        for _ in 0..<6 { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        // Without more taps the bee eventually hits the floor or a stalk and the game-over card appears.
        XCTAssertTrue(element(app, "gameOverCard").waitForExistence(timeout: 25))
        // The paid Continue offer only appears when the run scored at least 1 point (checked in the "over" screenshot).
    }
}
