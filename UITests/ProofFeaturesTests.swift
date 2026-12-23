import XCTest

@MainActor
final class ProofFeaturesTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-screen", "detail"] + arguments
        app.launch()
        return app
    }

    func testComparisonSheetOpensFromPackageTrap() {
        let app = launch(["-part", "ap3428", "-variant", "tsot25", "-scroll", "package-trap"])
        let banner = app.buttons["package-trap-banner"]
        XCTAssertTrue(banner.waitForExistence(timeout: 15))
        banner.tap()

        XCTAssertTrue(app.navigationBars["Pin Order Comparison"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
    }

    func testComparisonSheetOpensFromVariantNote() {
        let app = launch(["-part", "ap3428", "-variant", "a-tsot25", "-scroll", "package-trap"])
        let banner = app.buttons["package-trap-banner"]
        XCTAssertTrue(banner.waitForExistence(timeout: 15))
        banner.tap()

        XCTAssertTrue(app.navigationBars["Pin Order Comparison"].waitForExistence(timeout: 5))
    }

    func testDatasheetSourceLineExists() {
        let app = launch(["-part", "ap3428", "-variant", "tsot25", "-page", "2", "-scroll", "datasheet-source"])
        let sourceButton = app.buttons["datasheet-source-line"]
        XCTAssertTrue(sourceButton.waitForExistence(timeout: 15))
        XCTAssertTrue(sourceButton.label.contains("DS37417"))
        XCTAssertTrue(sourceButton.label.contains("Pinout on page 2"))
    }
}
