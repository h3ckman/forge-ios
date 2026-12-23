// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// The plate's letter keys on a hardware keyboard, after a drag on open canvas has given
/// Sampo3D's gesture view the keyboard focus (h3ckman/forge-ios#395): M, R and S choose the tool,
/// F starts laying on a face. Esc and ⌫ don't reach the canvas yet (h3ckman/forge-ios#397), so
/// they're non-strict expected failures, which pass either way. Runs on an iPad simulator in demo mode,
/// from the sample project's Print…, which opens its model on the plate. It's a UI test, in the `StoreScreenshots`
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
        app.launchArguments += ["-demo.enabled", "YES"]
        app.launch()
        openSamplePlate()

        // By its id: the inspector's title says "Plate" too.
        let canvas = app.descendants(matching: .any)["plate.canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 30), "the plate didn't open")
        XCTAssertTrue(wait(for: canvas, valueContains: "selected,"), "the part isn't selected: \(canvas.value ?? "")")
        let move = app.buttons["Move"]
        XCTAssertTrue(waitSelected(move), "the plate didn't start on Move")

        // A drag on open canvas orbits, and gives Sampo3D's gesture view the keyboard focus.
        let (start, end) = openCanvasDrag(on: canvas)
        // Expected failures below must not stop the test.
        continueAfterFailure = true
        start.press(forDuration: 0.1, thenDragTo: end)

        // Wait for the focus: R until it chooses Rotate. The simulator sometimes drops the first
        // key after a drag (h3ckman/forge-ios#395, on the device-pass list), so three tries at most.
        let rotate = app.buttons["Rotate"]
        var tries = 0
        repeat {
            tries += 1
            app.typeKey("r", modifierFlags: [])
        } while !waitSelected(rotate, timeout: 2) && tries < 3
        guard rotate.isSelected else {
            XCTFail("the canvas didn't take the keyboard after the drag: R didn't choose Rotate in \(tries) tries")
            return
        }
        XCTContext.runActivity(named: "The canvas took the keyboard: R chose Rotate on try \(tries)") { _ in }
        for (key, tool) in [("s", "Scale"), ("m", "Move"), ("r", "Rotate")] {
            app.typeKey(key, modifierFlags: [])
            XCTAssertTrue(waitSelected(app.buttons[tool]), "\(key.uppercased()) didn't choose \(tool)")
        }

        app.typeKey("f", modifierFlags: [])
        let layFlatPrompt = app.staticTexts["Tap a face to put it on the bed"]
        guard layFlatPrompt.waitForExistence(timeout: 5) else {
            XCTFail("F didn't start laying on a face")
            return
        }

        // Not strict, so they pass by themselves once #397 is fixed.
        let olderBug = XCTExpectedFailure.Options()
        olderBug.isStrict = false
        XCTExpectFailure("Esc doesn't reach the canvas yet: https://github.com/h3ckman/forge-ios/issues/397", options: olderBug) {
            app.typeKey(XCUIKeyboardKey.escape.rawValue, modifierFlags: [])
            XCTAssertTrue(waitGone(layFlatPrompt), "Esc didn't cancel laying on a face")
        }
        XCTExpectFailure("⌫ doesn't reach the canvas yet: https://github.com/h3ckman/forge-ios/issues/397", options: olderBug) {
            app.typeKey(XCUIKeyboardKey.delete.rawValue, modifierFlags: [])
            XCTAssertTrue(wait(for: canvas, valueContains: "0 objects"), "⌫ didn't delete the part: \(canvas.value ?? "")")
        }
        app.terminate()
    }

    // MARK: Getting there

    private let sampleName = "Twisted Vase"

    /// Library's sample project, then its page's Print…, which opens its model on the plate.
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
        let print = app.descendants(matching: .any).matching(identifier: "library.project.print").firstMatch
        XCTAssertTrue(print.waitForExistence(timeout: 15), "the project page didn't open")
        print.tap()
    }

    /// A drag on the part of the canvas people see: right of the object list and left of the
    /// inspector when they're open, and left of the model in the middle. The list and the
    /// inspector are columns of their own, found by their bars: one in the canvas's left half,
    /// one in its right half.
    private func openCanvasDrag(on canvas: XCUIElement) -> (XCUICoordinate, XCUICoordinate) {
        let frame = canvas.frame
        let bars = app.navigationBars.allElementsBoundByIndex.map(\.frame)
        let left = bars.filter { $0.maxX < frame.midX }.map(\.maxX).max() ?? frame.minX
        let right = bars.filter { $0.minX > frame.midX }.map(\.minX).min() ?? frame.maxX
        XCTAssertGreaterThan(right - left, frame.width / 3, "too little open canvas between \(left) and \(right)")
        let origin = canvas.coordinate(withNormalizedOffset: .zero)
        func point(_ x: Double, _ y: Double) -> XCUICoordinate {
            origin.withOffset(CGVector(dx: left - frame.minX + (right - left) * x, dy: frame.height * y))
        }
        return (point(0.15, 0.4), point(0.25, 0.45))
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
