import XCTest

@MainActor
final class PinTapTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-screen", "detail"] + arguments
        app.launch()
        return app
    }

    private func pin(_ number: String, in app: XCUIApplication, fullScreen: Bool = true) -> XCUIElement {
        let element = app.buttons["\(fullScreen ? "fullscreen" : "detail")-pin-\(number)"].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 15))
        return element
    }

    private func touch(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    private func assertSelected(_ number: String, in app: XCUIApplication) {
        XCTAssertTrue(app.staticTexts["PIN \(number)"].firstMatch.waitForExistence(timeout: 4))
    }

    func testTouchSelectsPinOnDetail() {
        let app = launch(["-part", "ne555"])
        touch(pin("4", in: app, fullScreen: false))
        assertSelected("4", in: app)
        touch(pin("7", in: app, fullScreen: false))
        assertSelected("7", in: app)
    }

    func testTouchSelectsPinFullScreen() {
        let app = launch(["-part", "ne555", "-fullscreen"])
        XCTAssertTrue(app.buttons["Close full-screen pinout"].waitForExistence(timeout: 15))
        touch(pin("4", in: app))
        assertSelected("4", in: app)
    }

    func testTouchSelectsPinWhenZoomed() {
        let app = launch(["-part", "stm32f103c8", "-fullscreen", "-zoom", "3", "-pin", "PA9"])
        XCTAssertTrue(app.buttons["Reset zoom to 1x"].waitForExistence(timeout: 15))
        assertSelected("30", in: app)
        touch(pin("31", in: app))
        assertSelected("31", in: app)
    }

    func testDoubleTapZoomsAndPinsStaySelectable() {
        let app = launch(["-part", "ne555", "-fullscreen"])
        XCTAssertTrue(app.buttons["Close full-screen pinout"].waitForExistence(timeout: 15))
        let reset = app.buttons["Reset zoom to 1x"]
        XCTAssertFalse(reset.exists)
        pin("3", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap()
        XCTAssertTrue(reset.waitForExistence(timeout: 4))
        touch(pin("3", in: app))
        assertSelected("3", in: app)
        reset.tap()
        XCTAssertTrue(reset.waitForNonExistence(timeout: 4))
    }

    func testPinchZoomsAndPinsStaySelectable() {
        let app = launch(["-part", "ne555", "-fullscreen"])
        XCTAssertTrue(app.buttons["Close full-screen pinout"].waitForExistence(timeout: 15))
        app.pinch(withScale: 1.6, velocity: 1)
        XCTAssertTrue(app.buttons["Reset zoom to 1x"].waitForExistence(timeout: 4))
        app.buttons["Reset zoom to 1x"].tap()
        touch(pin("6", in: app))
        assertSelected("6", in: app)
    }
}
