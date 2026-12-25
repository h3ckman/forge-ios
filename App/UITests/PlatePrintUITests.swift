// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// Printing from the plate by hand (h3ckman/forge-ios#460): the sample project's model sliced on the
/// device, the Print page, then Before Printing, on an iPhone (the inspector is a sheet) or an iPad (a
/// column). In demo mode, whose simulated printer is busy with another print, so Before Printing says
/// so while it's connected and nothing can start. `App/Tests/PlatePrintTests` covers an idle printer.
/// It's a UI test, in the `StoreScreenshots` plan's target and outside `Unit` and `Forge`:
/// `xcodebuild test -project Forge.xcodeproj -scheme Screenshots -testPlan StoreScreenshots -destination '<a simulator>' ARCHS=arm64 -only-testing:ForgeUITests/PlatePrintUITests`.
@MainActor
final class PlatePrintUITests: XCTestCase {
    private var app: XCUIApplication!
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testBeforePrintingStaysConnected() throws {
        // `tools/store/screenshots.sh` runs this target's plan for the store's pictures; it isn't for that.
        try XCTSkipIf(ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"] != nil, "a store screenshots run")
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES"]
        app.launch()
        openSamplePlate()
        slice()
        tap(identified("plate.hand-off"))
        tap(identified("plate.hand-off.print"))
        assertConnected("after opening Before Printing")
        snap("before-printing")

        if isPad {
            closeAndReopenTheInspector()
            try changeThePlateBehindThePage()
        }

        app.navigationBars["Before Printing"].buttons.firstMatch.tap()
        XCTAssertTrue(identified("plate.hand-off.print").waitForExistence(timeout: 20), "the Print page isn't connected after Back")
        snap("print-page")
        app.terminate()
    }

    /// Closed and opened again on the same page, the flow connects again.
    private func closeAndReopenTheInspector() {
        tap(identified("plate.inspector"))
        XCTAssertTrue(app.navigationBars["Before Printing"].waitForNonExistence(timeout: 10), "the inspector didn't close")
        tap(identified("plate.inspector"))
        assertConnected("after closing the inspector and opening it again")
    }

    /// On an iPad the plate stays in reach beside the page: a changed plate, then a new slice, block it.
    private func changeThePlateBehindThePage() throws {
        tap(identified("plate.undo"))
        tap(identified("plate.redo"))
        XCTAssertTrue(app.staticTexts["The plate or its settings changed since this slice. Slice again to print it."].waitForExistence(timeout: 10),
                      "a changed plate didn't block Before Printing")
        XCTAssertFalse(identified("preflight.start").isEnabled)
        snap("plate-changed")
        slice()
        XCTAssertTrue(app.staticTexts["The plate was sliced again. Go back to print the new slice."].waitForExistence(timeout: 20),
                      "a new slice didn't block Before Printing for the earlier one")
        XCTAssertFalse(identified("preflight.start").isEnabled)
        snap("sliced-again")
    }

    /// Before Printing is open and hears from the simulated printer, which is busy.
    private func assertConnected(_ moment: String) {
        XCTAssertTrue(app.navigationBars["Before Printing"].waitForExistence(timeout: 10), "Before Printing isn't open \(moment)")
        let busy = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "The printer is printing something else.")).firstMatch
        XCTAssertTrue(busy.waitForExistence(timeout: 10), "Before Printing isn't connected \(moment)")
        // Still there a while later: the page behind must not hang up.
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(busy.exists, "Before Printing lost the printer \(moment)")
        XCTAssertFalse(identified("preflight.start").isEnabled, "a busy printer can't start")
    }

    // MARK: Getting there

    private let sampleName = "Twisted Vase"

    /// Library's sample project, then its page's Print…, which opens its model on the plate.
    private func openSamplePlate() {
        openLibrary()
        let project = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@)", sampleName, "%")).firstMatch
        // The samples can be missing on the first launch after install (#166): launch once more.
        if !project.waitForExistence(timeout: 10) {
            app.terminate()
            app.launch()
            openLibrary()
        }
        tap(project)
        tap(identified("library.project.print"))
    }

    private func openLibrary() {
        // The iPad's tabs are buttons in the bar at the top, or cells in the sidebar, named by their symbol.
        let byID = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND (elementType == %d OR elementType == %d)", "books.vertical",
                                  XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.cell.rawValue))
            .firstMatch
        tap(isPad ? byID : app.tabBars.buttons["Library"].firstMatch)
    }

    private func slice() {
        tap(identified("plate.slice"))
        XCTAssertTrue(app.descendants(matching: .any)["plate.hand-off"].firstMatch.waitForExistence(timeout: 120), "the slice didn't finish")
    }

    /// The hittable element with this accessibility id, the widest when there are several.
    private func identified(_ id: String) -> XCUIElement {
        let matches = app.descendants(matching: .any).matching(identifier: id)
        _ = matches.firstMatch.waitForExistence(timeout: 20)
        return matches.allElementsBoundByIndex.filter(\.isHittable).max { $0.frame.width < $1.frame.width } ?? matches.firstMatch
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 30), "\(element) not found", file: file, line: line)
        element.tap()
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(name)-\(isPad ? "ipad" : "iphone")"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
