// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// The App Store screenshots, made the same way every release (docs/store/screenshots/README.md):
/// the app in demo mode (sample projects, the simulated printer), each key screen in light
/// and dark, saved as test attachments named `<nn>-<screen>-<device>-<appearance>`.
/// `tools/store/screenshots.sh` runs this on the iPhone 6.9″ and iPad 13″ simulators and
/// copies the attachments to `docs/store/screenshots/`. Its own test plan,
/// `StoreScreenshots.xctestplan`, keeps it out of `Unit` and `Forge`: it slices on the simulator.
@MainActor
final class StoreScreenshots: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// One appearance per run: `tools/store/screenshots.sh` sets the simulator's appearance
    /// and names it in `SCREENSHOT_APPEARANCE` (xcodebuild's `TEST_RUNNER_` prefix passes it
    /// on). Switching it from inside the test doesn't reach the app reliably.
    /// `SCREENSHOT_REBUILT=1` takes the rebuilt screens (`-overhaul.rebuilt YES`) instead.
    func testScreens() throws {
        let environment = ProcessInfo.processInfo.environment
        let appearance = environment["SCREENSHOT_APPEARANCE"] ?? "light"
        let rebuilt = environment["SCREENSHOT_REBUILT"] == "1"
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES", "-overhaul.rebuilt", rebuilt ? "YES" : "NO"]
        app.launch()
        let suffix = "\(UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone")-\(appearance)"

        // The first tap waits for launch to settle; a tap during it can land elsewhere.
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30) || app.cells["Library"].waitForExistence(timeout: 5))
        settle(3)
        openTab("Library")
        // The samples can be missing on the first launch after install (#166): launch once more.
        if !sampleProject.waitForExistence(timeout: 10) {
            app.terminate()
            app.launch()
            settle(3)
            openTab("Library")
        }
        if rebuilt { rebuiltScreens(suffix) } else { screens(suffix) }

        // Create's home, then Discover.
        openTab("Create")
        settle(2)
        snap("06-create", suffix)

        openTab("Discover")
        settle()
        snap("07-discover", suffix)
        app.terminate()
    }

    private let sampleName = "Twisted Vase"
    private let sampleFile = "Twisted Vase.gcode"

    /// The sample project's card in Library. The print's accessory names the vase too, with how
    /// far along it is ("Twisted Vase, 62% · …"), so the card is the button without a percentage.
    private var sampleProject: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@)", sampleName, "%")).firstMatch
    }

    // MARK: The screens before the rebuild

    /// The sample project with its slice, then its model on the plate, sliced on the device, its
    /// toolpath, and the simulated printer.
    private func screens(_ suffix: String) {
        tap(sampleProject)
        XCTAssertTrue(app.staticTexts[sampleFile].waitForExistence(timeout: 15), "the sample slice is missing")
        settle()
        snap("04-project", suffix)
        tap(app.staticTexts["\(sampleName).stl"])
        XCTAssertTrue(app.buttons["Slice"].firstMatch.waitForExistence(timeout: 30), "the plate didn't open")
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
        tap(app.buttons["Close"].firstMatch)

        // The simulated printer, part way through the vase.
        openTab("Printer")
        XCTAssertTrue(app.staticTexts[sampleFile].waitForExistence(timeout: 15), "the simulated printer isn't printing")
        settle(2)
        snap("05-printer", suffix)
    }

    // MARK: The rebuilt screens

    /// The sample project's page, then Print… puts its model on the plate, Slice slices it on the
    /// device, and the slice's Print… opens the hand-off; then the simulated printer.
    private func rebuiltScreens(_ suffix: String) {
        tap(sampleProject)
        XCTAssertTrue(app.descendants(matching: .any)["library.project"].waitForExistence(timeout: 15), "the project page didn't open")
        settle()
        snap("04-project", suffix)
        tap(identified("library.project.print"))
        XCTAssertTrue(identified("plate.slice").waitForExistence(timeout: 30), "the plate didn't open")
        settle(3)
        snap("01-plate", suffix)
        tap(identified("plate.slice"))
        XCTAssertTrue(identified("plate.hand-off").waitForExistence(timeout: 120), "the slice didn't finish")
        settle()
        snap("02-sliced", suffix)
        tap(identified("plate.hand-off"))
        settle(2)
        snap("03-print", suffix)
        // The hand-off sheet down, then the plate closed.
        app.swipeDown(velocity: .fast)
        settle()
        tap(identified("plate.close"))
        settle()

        // The simulated printer, part way through the vase.
        openTab("Printer")
        XCTAssertTrue(app.descendants(matching: .any)["printer.hero"].waitForExistence(timeout: 15), "the printer's dashboard didn't show")
        settle(2)
        snap("05-printer", suffix)
    }

    // MARK: Steps

    /// The tab bar on iPhone and in compact iPad windows; the sidebar's rows on a wide iPad.
    private func openTab(_ name: String) {
        let candidates = [app.tabBars.buttons[name], app.cells[name], app.buttons[name]].map(\.firstMatch)
        tap(candidates.first { $0.waitForExistence(timeout: 3) } ?? app.buttons[name].firstMatch)
    }

    /// The visible button with this label, the widest when there are several: on iPad the
    /// plate has a small Slice icon in its toolbar besides the inspector's Slice button.
    private func button(_ label: String) -> XCUIElement {
        _ = app.buttons[label].firstMatch.waitForExistence(timeout: 20)
        return app.buttons.matching(identifier: label).allElementsBoundByIndex
            .filter(\.isHittable).max { $0.frame.width < $1.frame.width } ?? app.buttons[label].firstMatch
    }

    /// The hittable element with this accessibility id, the widest when there are several.
    private func identified(_ id: String) -> XCUIElement {
        let matches = app.descendants(matching: .any).matching(identifier: id)
        _ = matches.firstMatch.waitForExistence(timeout: 5)
        return matches.allElementsBoundByIndex.filter(\.isHittable).max { $0.frame.width < $1.frame.width } ?? matches.firstMatch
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
