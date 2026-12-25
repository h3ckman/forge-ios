// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// An iPad's tabs, the smallest iPad's above all (h3ckman/forge-ios#164): Discover, Create, Library,
/// Printer and Search are all in reach in portrait and landscape, and Library's projects aren't
/// covered. The app's unit tests run on an iPhone, which has no bar at the top. Outside `Unit` and
/// `Forge`, as `PlatePrintUITests` is; run it on an iPad mini, and on a larger iPad:
/// `xcodebuild test -project Forge.xcodeproj -scheme Screenshots -testPlan StoreScreenshots -destination '<an iPad simulator>' ARCHS=arm64 -only-testing:ForgeUITests/TabBarUITests`.
@MainActor
final class TabBarUITests: XCTestCase {
    private var app: XCUIApplication!

    /// The tabs by their symbols, which name them in the bar and in the sidebar.
    private let tabs = ["sparkles", "plus.square.on.square", "books.vertical", "printer", "magnifyingglass"]

    override func setUp() async throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .pad, "an iPad's bar")
        try XCTSkipIf(ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"] != nil, "a store screenshots run")
    }

    func testPortrait() { checkTabs(in: .portrait, named: "portrait") }
    func testLandscape() { checkTabs(in: .landscapeLeft, named: "landscape") }

    /// Opened again on Library, where it was left, before the window's width is known.
    func testReopensOnLibrary() {
        XCUIDevice.shared.orientation = .portrait
        launch()
        tab("books.vertical").tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 3)
        app.terminate()
        launch()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 10), "it didn't open on Library")
        Thread.sleep(forTimeInterval: 2)
        snap("reopened")
        checkNothingCoversLibrary("portrait, reopened")
    }

    /// Turned to portrait with the sidebar beside Library, and back.
    func testTurningOnLibrary() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch()
        tab("books.vertical").tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 10))
        for (orientation, name) in [(UIDeviceOrientation.portrait, "turned to portrait"), (.landscapeLeft, "turned back")] {
            XCUIDevice.shared.orientation = orientation
            Thread.sleep(forTimeInterval: 3)
            snap(name)
            checkNothingCoversLibrary(name)
            for symbol in tabs { XCTAssertTrue(tab(symbol).isHittable, "\(symbol) is out of reach, \(name)") }
            let search = tab("magnifyingglass").frame
            for button in app.navigationBars["Library"].buttons.allElementsBoundByIndex {
                XCTAssertFalse(button.frame.intersects(search), "the bar covers \(button.label), \(name)")
            }
        }
    }

    private func launch() {
        app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES"]
        app.launch()
        XCTAssertTrue(tab("sparkles").waitForExistence(timeout: 30), "the app didn't open")
    }

    private func checkTabs(in orientation: UIDeviceOrientation, named name: String) {
        XCUIDevice.shared.orientation = orientation
        launch()

        for symbol in ["sparkles", "plus.square.on.square", "books.vertical", "printer"] {
            tab(symbol).tap()
            Thread.sleep(forTimeInterval: 2)
            snap("\(name)-\(symbol)")
            for other in tabs { XCTAssertTrue(tab(other).isHittable, "\(other) is out of reach on \(symbol), in \(name)") }
            XCTAssertFalse(app.buttons["Next Page"].exists, "the bar pages on \(symbol), in \(name)")
            if symbol == "books.vertical" { checkNothingCoversLibrary(name) }
        }
        app.terminate()
    }

    /// The sidebar, when it's open, sits beside Library's page and not over it. On an iPad larger
    /// than the mini, in portrait, iOS opens it over the page.
    private func checkNothingCoversLibrary(_ name: String) {
        guard app.frame.width < 800 || app.frame.width > app.frame.height else { return }
        let sidebar = app.collectionViews.containing(.cell, identifier: "books.vertical").firstMatch
        guard sidebar.exists, sidebar.isHittable else { return }
        let covered = app.navigationBars["Library"].buttons.allElementsBoundByIndex.filter { $0.frame.intersects(sidebar.frame) }
        XCTAssertTrue(covered.isEmpty, "the sidebar covers Library, in \(name)")
        XCTAssertLessThan(sidebar.frame.width, app.frame.width / 3, "the sidebar takes too much of Library, in \(name)")
    }

    /// A tab's button in the bar or its cell in the sidebar, the one in reach when there are both.
    private func tab(_ symbol: String) -> XCUIElement {
        let matches = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND (elementType == %d OR elementType == %d)", symbol,
                        XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.cell.rawValue))
        return matches.allElementsBoundByIndex.first(where: \.isHittable) ?? matches.firstMatch
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
