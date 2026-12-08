import XCTest
@testable import NeonSkyway

final class RulesTests: XCTestCase {
    func testDifficultyRampsAndCaps() {
        XCTAssertLessThan(Difficulty.speed(score: 0), Difficulty.speed(score: 20))
        XCTAssertEqual(Difficulty.speed(score: 500), 100)
        XCTAssertGreaterThan(Difficulty.gap(score: 0), Difficulty.gap(score: 20))
        XCTAssertEqual(Difficulty.gap(score: 500), 80)
        XCTAssertFalse(Difficulty.moving(score: 14))
        XCTAssertTrue(Difficulty.moving(score: 15))
    }

    func testDayNightCycle() {
        XCTAssertEqual(Difficulty.night(progress: 0), 0, accuracy: 0.001)
        XCTAssertEqual(Difficulty.night(progress: 35), 1, accuracy: 0.001)
        XCTAssertEqual(Difficulty.night(progress: 70), 0, accuracy: 0.001)
    }

    func testGarageBuying() {
        var g = Garage(cells: 50, owned: [])
        let ember = Skin.all.first { $0.id == "ember" }!
        let mint = Skin.all.first { $0.id == "mint" }!
        XCTAssertTrue(g.owns(Skin.all[0]))
        XCTAssertFalse(g.buy(mint))
        XCTAssertTrue(g.buy(ember))
        XCTAssertEqual(g.cells, 10)
        XCTAssertFalse(g.buy(ember))
        XCTAssertTrue(g.owns(ember))
    }

    func testDevilSkinPrice() {
        XCTAssertEqual(Skin.all.first { $0.id == "devil" }?.cost, 600)
        XCTAssertEqual(Skin.all.count, 7)
    }

    func testSkinsAreUniqueAndAffordableInOrder() {
        XCTAssertEqual(Set(Skin.all.map(\.id)).count, Skin.all.count)
        XCTAssertEqual(Skin.all.map(\.cost), Skin.all.map(\.cost).sorted())
    }
}
