// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// The plate's letter keys on a hardware keyboard, after a drag on the canvas has given
/// Sampo3D's gesture view the keyboard focus (h3ckman/forge-ios#395): M, R and S choose the tool,
/// F starts laying on a face. Esc and ⌫ don't reach the canvas yet (h3ckman/forge-ios#397), so
/// they're expected failures until that's fixed. Runs on an iPad simulator in demo mode, on the
/// old screens, from the sample project's model. It's a UI test, in the `StoreScreenshots`
/// plan's target and outside `Unit` and `Forge`:
/// `xcodebuild test -project Forge.xcodeproj -scheme Screenshots -testPlan StoreScreenshots -destination '<an iPad simulator>' ARCHS=arm64 -only-testing:ForgeUITests/PlateKeyboardUITests`.
@MainActor
final class PlateKeyboardUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testLetterKeysReachThePlateAfterAGesture() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "needs an iPad, for the hardware keyboard")
        // `tools/store/screenshots.sh` runs this target's plan for the store's pictures; it isn't for that.
        try XCTSkipIf(ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"] != nil, "a store screenshots run")
        XCUIDevice.shared.orientation = .landscapeLeft
        app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES", "-overhaul.rebuilt", "NO"]
        app.launch()
        openSamplePlate()

        let canvas = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Plate")).firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 30), "the plate didn't open")
        XCTAssertTrue(wait(for: canvas, valueContains: "selected,"), "the part isn't selected: \(canvas.value ?? "")")
        let move = app.buttons["Move (M)"]
        XCTAssertTrue(waitSelected(move), "the plate didn't start on Move")

        // A drag on empty space orbits, and gives Sampo3D's gesture view the keyboard focus.
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.15))
        // Expected failures below must not stop the test.
        continueAfterFailure = true
        start.press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.2)))

        // The first key after the drag is sometimes dropped in the simulator (h3ckman/forge-ios#395,
        // on the device-pass list): a miss is recorded, and R once more must work.
        let rotate = app.buttons["Rotate (R)"]
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure("the first key after a drag may be dropped: https://github.com/h3ckman/forge-ios/issues/395", options: options) {
            app.typeKey("r", modifierFlags: [])
            XCTAssertTrue(waitSelected(rotate, timeout: 3), "the first R after the drag was dropped")
        }
        for (key, tool) in [("r", "Rotate (R)"), ("s", "Scale (S)"), ("m", "Move (M)")] {
            app.typeKey(key, modifierFlags: [])
            XCTAssertTrue(waitSelected(app.buttons[tool]), "\(key.uppercased()) didn't choose \(tool)")
        }

        app.typeKey("f", modifierFlags: [])
        let layFlatPrompt = app.staticTexts["Tap a face to put it on the bed"]
        XCTAssertTrue(layFlatPrompt.waitForExistence(timeout: 5), "F didn't start laying on a face")

        XCTExpectFailure("Esc doesn't reach the canvas yet: https://github.com/h3ckman/forge-ios/issues/397") {
            app.typeKey(XCUIKeyboardKey.escape.rawValue, modifierFlags: [])
            XCTAssertTrue(waitGone(layFlatPrompt), "Esc didn't cancel laying on a face")
        }
        XCTExpectFailure("⌫ doesn't reach the canvas yet: https://github.com/h3ckman/forge-ios/issues/397") {
            app.typeKey(XCUIKeyboardKey.delete.rawValue, modifierFlags: [])
            XCTAssertTrue(wait(for: canvas, valueContains: "0 objects"), "⌫ didn't delete the part: \(canvas.value ?? "")")
        }
        app.terminate()
    }

    // MARK: Getting there

    private let sampleName = "Twisted Vase"

    /// Library's sample project, then its model, which opens on the plate.
    private func openSamplePlate() {
        // The iPad's tabs are buttons in the bar at the top, or cells in the sidebar, named by their symbol.
        let library = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND (elementType == %d OR elementType == %d)", "books.vertical",
                                  XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.cell.rawValue))
            .firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: 30), "the app didn't launch to its tabs")
        library.tap()
        let project = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@)", sampleName, "%")).firstMatch
        // The samples can be missing on the first launch after install (#166): launch once more.
        if !project.waitForExistence(timeout: 10) {
            app.terminate()
            app.launch()
            XCTAssertTrue(library.waitForExistence(timeout: 30), "the app didn't launch to its tabs")
            library.tap()
        }
        XCTAssertTrue(project.waitForExistence(timeout: 20), "the sample project is missing")
        project.tap()
        let model = app.staticTexts["\(sampleName).stl"]
        XCTAssertTrue(model.waitForExistence(timeout: 15), "the sample model is missing")
        model.tap()
    }

    // MARK: Waiting

    private func wait(for element: XCUIElement, valueContains text: String, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "value CONTAINS %@", text)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout) == .completed
    }

    private func waitSelected(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "isSelected == true")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout) == .completed
    }

    private func waitGone(_ element: XCUIElement, timeout: TimeInterval = 3) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout) == .completed
    }
}
