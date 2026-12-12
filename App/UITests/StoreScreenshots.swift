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

    /// One appearance per run: `tools/store/screenshots.sh` sets the simulator's appearance
    /// and names it in `SCREENSHOT_APPEARANCE` (xcodebuild's `TEST_RUNNER_` prefix passes it
    /// on). Switching it from inside the test doesn't reach the app reliably.
    func testScreens() throws {
        let appearance = ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"] ?? "light"
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES"]
        app.launch()
        let suffix = "\(UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone")-\(appearance)"

        // The sample project with its slice, then its model on the plate, sliced on the device.
        // The first tap waits for launch to settle; a tap during it can land elsewhere.
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30) || app.cells["Projects"].waitForExistence(timeout: 5))
        settle(3)
        openTab("Projects")
        if !app.staticTexts["Twisted Vase"].waitForExistence(timeout: 10) {
            app.terminate()
            app.launch()
            settle(3)
            openTab("Projects")
        }
        tap(app.staticTexts["Twisted Vase"])
        XCTAssertTrue(app.staticTexts[sampleFile].waitForExistence(timeout: 15), "the sample slice is missing")
        settle()
        snap("04-project", suffix)
        tap(app.staticTexts["Twisted Vase.stl"])
        XCTAssertTrue(app.buttons["Slice"].firstMatch.waitForExistence(timeout: 30), "the Workspace didn't open")
        settle()
        snap("01-plate", suffix)
        tap(button("Slice"))
        let summary = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "Print time")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 120), "the slice didn't finish")
        settle()
        snap("02-sliced", suffix)
        tap(button("Preview"))
        settle(4)
        snap("03-preview", suffix)
        closeWorkspace()

        // The simulated printer, part way through the vase.
        openTab("Printer")
        XCTAssertTrue(app.staticTexts[sampleFile].waitForExistence(timeout: 15), "the simulated printer isn't printing")
        settle(2)
        snap("05-printer", suffix)

        // Discover before Create: Create's dark camera screen keeps the window dark after it (#103).
        openTab("Discover")
        settle()
        snap("07-discover", suffix)

        openTab("Create")
        settle(2)
        snap("06-create", suffix)
        app.terminate()
    }

    private let sampleFile = "Twisted Vase.gcode"

    // MARK: Steps

    /// The tab bar on iPhone and in compact iPad windows; the sidebar's rows on a wide iPad.
    private func openTab(_ name: String) {
        let candidates = [app.tabBars.buttons[name], app.cells[name], app.buttons[name]].map(\.firstMatch)
        tap(candidates.first { $0.waitForExistence(timeout: 3) } ?? app.buttons[name].firstMatch)
    }

    /// The visible button with this label, the widest when there are several: on iPad the
    /// Workspace has a small Slice icon in its toolbar besides the inspector's Slice button.
    private func button(_ label: String) -> XCUIElement {
        _ = app.buttons[label].firstMatch.waitForExistence(timeout: 20)
        return app.buttons.matching(identifier: label).allElementsBoundByIndex
            .filter(\.isHittable).max { $0.frame.width < $1.frame.width } ?? app.buttons[label].firstMatch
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
        // A landscape screenshot comes as portrait pixels with a rotation flag; App Store
        // Connect wants the pixels upright (2752 × 2064 on the 13-inch iPad).
        let image = XCUIScreen.main.screenshot().image
        let upright = UIGraphicsImageRenderer(size: image.size, format: {
            let format = UIGraphicsImageRendererFormat()
            format.scale = image.scale
            return format
        }()).image { _ in image.draw(at: .zero) }
        let attachment = XCTAttachment(data: upright.pngData() ?? Data(), uniformTypeIdentifier: "public.png")
        attachment.name = "\(name)-\(suffix)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
