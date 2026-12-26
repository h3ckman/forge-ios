// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// A page under a pinned row of chips (ForgeUI's `stickyBar`) follows a slow drag: it moves as
/// far as the finger does while the large title folds away. Runs on an iPhone simulator in demo
/// mode, at a large text size, so Library's samples are longer than the screen. It's a UI test,
/// in the `StoreScreenshots` plan's target and outside `Unit` and `Forge`:
/// `xcodebuild test -project Forge.xcodeproj -scheme Screenshots -testPlan StoreScreenshots -destination '<an iPhone simulator>' ARCHS=arm64 -only-testing:ForgeUITests/PinnedBarUITests`.
@MainActor
final class PinnedBarUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testTheLibraryFollowsASlowDrag() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "needs an iPhone, where the large title folds away")
        // `tools/store/screenshots.sh` runs this target's plan for the store's pictures; it isn't for that.
        try XCTSkipIf(ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"] != nil, "a store screenshots run")
        let app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES",
                                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        let card = app.descendants(matching: .any).matching(identifier: "library.card").firstMatch
        // The first launch after install can miss the samples (h3ckman/forge-ios#166), and a busy
        // Mac's simulator the text size: launch again until they fill the screen in one column.
        var launches = 0
        repeat {
            openLibrary(app)
            launches += 1
        } while !(card.waitForExistence(timeout: 10) && card.frame.width > app.frame.width / 2) && launches < 3
        XCTAssertTrue(card.exists, "Library shows no samples")
        XCTAssertGreaterThan(card.frame.width, app.frame.width / 2, "Library isn't at the large text size")
        // The samples keep arriving for a moment after the first.
        Thread.sleep(forTimeInterval: 2)
        keepPicture(of: app, named: "before")

        let distance: CGFloat = 140
        let before = card.frame.minY
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -distance)),
                    withVelocity: 90, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: 1)
        let moved = before - card.frame.minY
        keepPicture(of: app, named: "after")

        // Letting go may settle the title or the search field open or shut, half its height at most.
        XCTAssertEqual(moved, distance, accuracy: 40, "a \(Int(distance))-point drag moved the page \(Int(moved)) points")
    }

    private func openLibrary(_ app: XCUIApplication) {
        app.terminate()
        app.launch()
        let library = app.tabBars.buttons["Library"]
        XCTAssertTrue(library.waitForExistence(timeout: 30), "the tab bar didn't show")
        library.tap()
    }

    private func keepPicture(of app: XCUIApplication, named name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
