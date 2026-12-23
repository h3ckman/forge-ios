// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// Apple's accessibility audit (`performAccessibilityAudit`) over the app's rebuilt screens, in
/// demo mode on an iPhone, in one look per run: Light, Dark, or Light with Increase Contrast
/// (`docs/plans/ship-checks.md`). Contrast is audited in every look; the other audits, which
/// don't change with the look, in Light. A finding fails the test with its screen and element,
/// unless `AuditAllowlist` accepts it with a reason.
///
/// The simulator's look is set before the run, which `tools/audit/run.sh` does for all three
/// (from inside a test it doesn't reach the app reliably); the run names it in `AUDIT_LOOK`,
/// passed as `TEST_RUNNER_AUDIT_LOOK`. It runs in the `Audit` plan only:
/// `tools/audit/run.sh <simulator udid>`.
@MainActor
final class AccessibilityAuditUITests: XCTestCase {
    /// The screens it audits, in the order it walks them.
    enum Screen: String, Sendable {
        case discover = "Discover"
        case create = "Create"
        case library = "Library"
        case settings = "Settings"
        case project = "the project page"
        case platePrepare = "the plate in Prepare"
        case platePreview = "the plate in Preview"
        case printSheet = "the print sheet"
        case printer = "the Printer dashboard while printing"
        case health = "Printer Health"
    }

    /// The look a run audits, as `AUDIT_LOOK` names it.
    enum Look: String, Sendable {
        case light
        case dark
        case lightContrast = "light-contrast"

        var appearance: XCUIDevice.Appearance { self == .dark ? .dark : .light }
        var increasedContrast: Bool { self == .lightContrast }
        var types: XCUIAccessibilityAuditType { self == .light ? .all : .contrast }
    }

    private var app: XCUIApplication!
    private var look = Look.light
    /// How many findings each allowlist entry accepted in this run.
    private var matches: [Int: Int] = [:]

    override func setUp() async throws {
        continueAfterFailure = true
    }

    func testRebuiltScreens() throws {
        look = try lookOfThisRun()
        app = XCUIApplication()
        app.launchArguments += ["-demo.enabled", "YES"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 30), "the app didn't launch to its tabs")
        settle(3)

        openTab("Discover")
        audit(.discover)
        openTab("Create")
        audit(.create)
        openTab("Library")
        // The samples can be missing on the first launch after install (#166): launch once more.
        if !sampleProject.waitForExistence(timeout: 10) {
            app.terminate()
            app.launch()
            settle(3)
            openTab("Library")
        }
        audit(.library)

        tap(identified("library.settings"))
        audit(.settings)
        tap(identified("settings.close"))
        settle()

        tap(sampleProject)
        XCTAssertTrue(identified("library.project").waitForExistence(timeout: 15), "the project page didn't open")
        audit(.project)

        tap(identified("library.project.print"))
        XCTAssertTrue(identified("plate.slice").waitForExistence(timeout: 30), "the plate didn't open")
        settle(3)
        audit(.platePrepare)
        tap(identified("plate.slice"))
        XCTAssertTrue(identified("plate.hand-off").waitForExistence(timeout: 120), "the slice didn't finish")
        settle()
        audit(.platePreview)
        tap(identified("plate.hand-off"))
        settle(2)
        audit(.printSheet)
        app.swipeDown(velocity: .fast)
        settle()
        tap(identified("plate.close"))
        settle()

        openTab("Printer")
        XCTAssertTrue(identified("printer.hero").waitForExistence(timeout: 15), "the printer's dashboard didn't show")
        settle(2)
        audit(.printer)
        tap(identified("printer.health"))
        settle(2)
        audit(.health)

        // The list only shrinks: an entry nothing matched has outlived its finding.
        for (index, entry) in AuditAllowlist.entries.enumerated() where entry.look == look && matches[index, default: 0] == 0 {
            XCTFail("AuditAllowlist's entry for \(entry.element) on \(entry.screen.rawValue) matched nothing in \(look.rawValue): remove it")
        }
        app.terminate()
    }

    // MARK: The audit

    /// Audits what's on screen; a finding the allowlist doesn't accept fails the test, with the
    /// entry that would accept it.
    private func audit(_ screen: Screen) {
        XCTContext.runActivity(named: "Audit \(screen.rawValue), \(look.rawValue)") { _ in
            do {
                try app.performAccessibilityAudit(for: look.types) { issue in
                    let element = Self.name(of: issue.element)
                    let message = issue.compactDescription
                    if let index = AuditAllowlist.entry(for: issue.auditType, element: element, message: message, on: screen, in: self.look) {
                        let count = self.matches[index, default: 0] + 1
                        self.matches[index] = count
                        if case .unnamed(_, let atMost) = AuditAllowlist.entries[index].element, count > atMost {
                            XCTFail("\(screen.rawValue), \(self.look.rawValue): '\(message)' on an unnamed element \(count) times, more than the \(atMost) accepted")
                        }
                        return true
                    }
                    let named: AuditAllowlist.Element = element.map { .named($0) } ?? .unnamed(message: message, atMost: 1)
                    XCTFail("\(screen.rawValue), \(self.look.rawValue): \(message) on \(named). \(issue.detailedDescription) "
                        + "ALLOWLIST .init(.\(screen), .\(self.look), \(Self.literal(issue.auditType)), \(Self.literal(named)), \"<issue>\")")
                    return true
                }
            } catch {
                XCTFail("\(screen.rawValue), \(look.rawValue): the audit didn't run: \(error)")
            }
        }
    }

    /// An element as the allowlist names it: its id, or its label when it has none, with live
    /// values masked; nil when it's gone.
    private static func name(of element: XCUIElement?) -> String? {
        guard let element, element.exists else { return nil }
        return AuditAllowlist.name(element.identifier.isEmpty ? element.label : element.identifier)
    }

    /// An audit type as Swift writes it, for the line a failure prints.
    private static func literal(_ type: XCUIAccessibilityAuditType) -> String {
        let names: [(XCUIAccessibilityAuditType, String)] = [
            (.contrast, ".contrast"), (.elementDetection, ".elementDetection"), (.hitRegion, ".hitRegion"),
            (.sufficientElementDescription, ".sufficientElementDescription"), (.dynamicType, ".dynamicType"),
            (.textClipped, ".textClipped"), (.trait, ".trait"),
        ]
        return names.first { $0.0 == type }?.1 ?? "XCUIAccessibilityAuditType(rawValue: \(type.rawValue))"
    }

    private static func literal(_ element: AuditAllowlist.Element) -> String {
        switch element {
        case .named(let name): ".named(\(String(reflecting: name)))"
        case .unnamed(let message, let count): ".unnamed(message: \(String(reflecting: message)), atMost: \(count))"
        }
    }

    /// The run's look, checked against the simulator's: an audit in the wrong look proves nothing.
    private func lookOfThisRun() throws -> Look {
        let named = ProcessInfo.processInfo.environment["AUDIT_LOOK"]
        guard let named, let look = Look(rawValue: named) else {
            throw AuditSetupError("AUDIT_LOOK is \(named.map { "'\($0)'" } ?? "missing"); run the audit with tools/audit/run.sh")
        }
        guard XCUIDevice.shared.appearance == look.appearance else {
            throw AuditSetupError("the simulator's appearance isn't \(look.rawValue)'s; set it with `xcrun simctl ui <udid> appearance`")
        }
        guard UIAccessibility.isDarkerSystemColorsEnabled == look.increasedContrast else {
            throw AuditSetupError("Increase Contrast is \(UIAccessibility.isDarkerSystemColorsEnabled ? "on" : "off"), not as \(look.rawValue) needs; set it with `xcrun simctl ui <udid> increase_contrast`")
        }
        return look
    }

    private struct AuditSetupError: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    // MARK: Getting around

    private let sampleName = "Twisted Vase"

    /// The sample project's card in Library, not the print accessory that names it with a percentage.
    private var sampleProject: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@)", sampleName, "%")).firstMatch
    }

    private func openTab(_ name: String) {
        tap(app.tabBars.buttons[name].firstMatch)
        settle()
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

    /// Lets a screen's arrival and its first data land before it's audited.
    private func settle(_ seconds: TimeInterval = 1.5) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
