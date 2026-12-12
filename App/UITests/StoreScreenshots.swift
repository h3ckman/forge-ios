// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// The App Store screenshots, made the same way every release (docs/store/screenshots/README.md):
/// the app in demo mode (sample projects, the simulated printer), each key screen in light
/// and dark, saved as test attachments named `<nn>-<screen>-<device>-<appearance>`.
/// `tools/store/screenshots.sh` runs this on the iPhone 6.9″ and iPad 13″ simulators and
/// copies the attachments to `docs/store/screenshots/`.
@MainActor
final class StoreScreenshots: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testLight() throws { try capture(.light) }
    func testDark() throws { try capture(.dark) }

    private func capture(_ appearance: XCUIDevice.Appearance) throws {
        XCUIDevice.shared.appearance = appearance
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES"]
        app.launch()
        let suffix = "\(UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone")-\(appearance == .dark ? "dark" : "light")"

        // The sample project with its slice, then its model on the plate, sliced on the device.
        openTab("Projects")
        tap(app.staticTexts["Twisted Vase"])
        XCTAssertTrue(app.staticTexts[sampleFile].waitForExistence(timeout: 15), "the sample slice is missing")
        settle()
        snap("04-project", suffix)
        tap(app.staticTexts["Twisted Vase.stl"])
        XCTAssertTrue(app.buttons["Slice"].waitForExistence(timeout: 30), "the Workspace didn't open")
        settle()
        snap("01-plate", suffix)
        tap(app.buttons["Slice"])
        let summary = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "Print time")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 120), "the slice didn't finish")
        settle()
        snap("02-sliced", suffix)
        tap(app.buttons["Preview"].firstMatch)
        settle(4)
        snap("03-preview", suffix)
        closeWorkspace()

        // The simulated printer, part way through the vase.
        openTab("Printer")
        XCTAssertTrue(app.staticTexts[sampleFile].waitForExistence(timeout: 15), "the simulated printer isn't printing")
        settle(2)
        snap("05-printer", suffix)

        openTab("Create")
        settle(2)
        snap("06-create", suffix)

        openTab("Discover")
        settle()
        snap("07-discover", suffix)
        app.terminate()
    }

    private let sampleFile = "Twisted Vase.gcode"

    // MARK: Steps

    /// The tab bar on iPhone, the sidebar or top tabs on iPad.
    private func openTab(_ name: String) {
        let tab = app.tabBars.buttons[name].exists ? app.tabBars.buttons[name] : app.buttons[name].firstMatch
        tap(tab)
    }

    private func closeWorkspace() {
        tap(app.buttons["Close"].firstMatch)
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 20), "\(element) not found", file: file, line: line)
        element.tap()
    }

    /// Lets animations, the plate's first frames and the printer's next update land.
    private func settle(_ seconds: TimeInterval = 1.5) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func snap(_ name: String, _ suffix: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(name)-\(suffix)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
