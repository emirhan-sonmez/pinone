import XCTest

@MainActor
final class ExploreTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + arguments
        app.launch()
        return app
    }

    func testExploreGroupCategoryAndPartPinout() {
        let app = launch(["-screen", "explore"])

        let powerGroup = app.buttons["explore-group-power-supply"]
        XCTAssertTrue(powerGroup.waitForExistence(timeout: 15))
        powerGroup.tap()

        XCTAssertTrue(app.navigationBars["Power supply"].waitForExistence(timeout: 5))
        let ldoCategory = app.buttons["explore-category-ldo"]
        XCTAssertTrue(ldoCategory.waitForExistence(timeout: 5))
        ldoCategory.tap()

        XCTAssertTrue(app.navigationBars["LDO regulators"].waitForExistence(timeout: 5))
        let lp5907Row = app.buttons["category-part-lp5907"]
        XCTAssertTrue(lp5907Row.waitForExistence(timeout: 5))
        lp5907Row.tap()

        let pinQuery = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Pin "))
        XCTAssertTrue(pinQuery.firstMatch.waitForExistence(timeout: 10))
    }

    func testExploreSectionReachableFromHomeWithFavoritesAndRecents() {
        let app = launch(["-screen", "search"])

        let powerGroup = app.buttons["explore-group-power-supply"]
        XCTAssertTrue(powerGroup.waitForExistence(timeout: 15))
        XCTAssertTrue(powerGroup.isHittable)
        powerGroup.tap()

        XCTAssertTrue(app.navigationBars["Power supply"].waitForExistence(timeout: 5))
    }

    func testDetailCategoryLabelOpensCategoryPartList() {
        let app = launch(["-screen", "detail", "-part", "lp5907"])

        let categoryButton = app.buttons["detail-category-label"]
        XCTAssertTrue(categoryButton.waitForExistence(timeout: 15))
        XCTAssertTrue(categoryButton.label.contains("LDO regulators"))
        categoryButton.tap()

        XCTAssertTrue(app.navigationBars["LDO regulators"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["category-part-ams1117"].waitForExistence(timeout: 5))
    }

    func testRecentPartOpensFromHome() {
        let app = launch(["-screen", "search"])
        let recent = app.buttons["recents-ne555"]
        XCTAssertTrue(recent.waitForExistence(timeout: 15))
        recent.tap()
        XCTAssertTrue(app.buttons["detail-pin-1"].waitForExistence(timeout: 10))
    }
}
