// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

/// The accessibility audit's accepted findings (`AccessibilityAuditUITests`), like the Gallery's
/// `LintAllowlist`. Each names one finding exactly, by screen, look, audit type and element, and
/// gives the issue that tracks its fix as the reason; any other finding fails. An entry nothing
/// matched in a run of its look fails too, so the list only shrinks.
///
/// Elements are named by their accessibility id, or their label when they have none, with live
/// values masked so a name holds from run to run (`AuditAllowlist.name(_:)`). A finding whose
/// element is gone by the time it's read is matched by the audit's own message instead, at most
/// as many times as it was found when it was accepted: coarser, so its issue says so.
enum AuditAllowlist {
    typealias Screen = AccessibilityAuditUITests.Screen
    typealias Look = AccessibilityAuditUITests.Look

    /// How an entry names the element a finding is about.
    enum Element: Sendable, Equatable, CustomStringConvertible {
        /// The element's id, or its label, as `name(_:)` gives it.
        case named(String)
        /// An element gone before it could be read: the audit's message, at most this many times.
        case unnamed(message: String, atMost: Int)

        var description: String {
            switch self {
            case .named(let name): "'\(name)'"
            case .unnamed(let message, let count): "an unnamed element ('\(message)', at most \(count))"
            }
        }
    }

    struct Entry: Sendable {
        let screen: Screen
        let look: Look
        let type: XCUIAccessibilityAuditType
        let element: Element
        /// The issue that tracks its fix.
        let reason: String

        init(_ screen: Screen, _ look: Look, _ type: XCUIAccessibilityAuditType, _ element: Element, _ reason: String) {
            (self.screen, self.look, self.type, self.element, self.reason) = (screen, look, type, element, reason)
        }
    }

    // Each sub-issue of h3ckman/forge-ios#442, "Accessibility fixes".
    /// Contrast over pictures, tinted cards and the canvas.
    static let overPictures = "https://github.com/h3ckman/forge-ios/issues/446"
    /// Contrast of the print bar and the Demo chip.
    static let printBar = "https://github.com/h3ckman/forge-ios/issues/447"
    /// Contrast of Library's chips, Select and tile titles.
    static let libraryChips = "https://github.com/h3ckman/forge-ios/issues/448"
    /// Gray text and the accent as text nearly pass.
    static let grayAndAccentText = "https://github.com/h3ckman/forge-ios/issues/449"
    /// Dynamic Type the audit says doesn't fully scale.
    static let dynamicType = "https://github.com/h3ckman/forge-ios/issues/450"
    /// Text clipped, and one small hit area.
    static let clippedText = "https://github.com/h3ckman/forge-ios/issues/451"

    static let entries: [Entry] = [
        // Contrast over pictures, tinted cards and the canvas: h3ckman/forge-ios#446
        .init(.discover, .light, .contrast, .named("FROM NASA"), overPictures),
        .init(.discover, .light, .contrast, .named("Fits Workshop"), overPictures),
        .init(.discover, .light, .contrast, .named("Flagstone mini bases"), overPictures),
        .init(.discover, .light, .contrast, .named("NASA"), overPictures),
        .init(.discover, .light, .contrast, .named("NASA/JPL-Caltech"), overPictures),
        .init(.discover, .light, .contrast, .named("Perseverance\'s wheel and the tube it seals rock samples in, from the files NASA\'s engineers share."), overPictures),
        .init(.discover, .light, .contrast, .named("Public Domain"), overPictures),
        .init(.discover, .light, .contrast, .named("Six round bases with a raised flagstone top, every stone different: four # mm and two # mm."), overPictures),
        .init(.discover, .light, .contrast, .named("THINGFORGE ORIGINALS"), overPictures),
        .init(.discover, .light, .contrast, .named("Thingforge"), overPictures),
        .init(.discover, .light, .contrast, .named("Twisted vase"), overPictures),
        .init(.discover, .dark, .contrast, .named("Fits Workshop"), overPictures),
        .init(.discover, .dark, .contrast, .named("Flagstone mini bases"), overPictures),
        .init(.discover, .dark, .contrast, .named("NASA/JPL-Caltech"), overPictures),
        .init(.discover, .dark, .contrast, .named("Perseverance\'s wheel and the tube it seals rock samples in, from the files NASA\'s engineers share."), overPictures),
        .init(.discover, .dark, .contrast, .named("Public Domain"), overPictures),
        .init(.discover, .dark, .contrast, .named("Six round bases with a raised flagstone top, every stone different: four # mm and two # mm."), overPictures),
        .init(.discover, .dark, .contrast, .named("THINGFORGE ORIGINALS"), overPictures),
        .init(.discover, .dark, .contrast, .named("Thingforge"), overPictures),
        .init(.discover, .dark, .contrast, .named("Twisted vase"), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("Fits Workshop"), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("Flagstone mini bases"), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("NASA/JPL-Caltech"), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("Perseverance\'s wheel and the tube it seals rock samples in, from the files NASA\'s engineers share."), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("Public Domain"), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("Six round bases with a raised flagstone top, every stone different: four # mm and two # mm."), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("THINGFORGE ORIGINALS"), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("Thingforge"), overPictures),
        .init(.discover, .lightContrast, .contrast, .named("Twisted vase"), overPictures),
        .init(.create, .light, .contrast, .named("A name on a plate that follows the letters, with a ring hole."), overPictures),
        .init(.create, .light, .contrast, .named("A spacer, round holder, box with a lid or block, to your sizes"), overPictures),
        .init(.create, .light, .contrast, .named("Describe It"), overPictures),
        .init(.create, .light, .contrast, .named("Make a Part"), overPictures),
        .init(.create, .light, .contrast, .named("Measure a Part"), overPictures),
        .init(.create, .light, .contrast, .named("Say what you need; AI picks and fills a generator"), overPictures),
        .init(.create, .light, .contrast, .named("Scan an Object"), overPictures),
        .init(.create, .dark, .contrast, .named("A name on a plate that follows the letters, with a ring hole."), overPictures),
        .init(.create, .dark, .contrast, .named("A spacer, round holder, box with a lid or block, to your sizes"), overPictures),
        .init(.create, .dark, .contrast, .named("Describe It"), overPictures),
        .init(.create, .dark, .contrast, .named("Make a Part"), overPictures),
        .init(.create, .dark, .contrast, .named("Measure a Part"), overPictures),
        .init(.create, .dark, .contrast, .named("Say what you need; AI picks and fills a generator"), overPictures),
        .init(.create, .dark, .contrast, .named("Scan an Object"), overPictures),
        .init(.create, .lightContrast, .contrast, .named("A name on a plate that follows the letters, with a ring hole."), overPictures),
        .init(.create, .lightContrast, .contrast, .named("A spacer, round holder, box with a lid or block, to your sizes"), overPictures),
        .init(.create, .lightContrast, .contrast, .named("Describe It"), overPictures),
        .init(.create, .lightContrast, .contrast, .named("Make a Part"), overPictures),
        .init(.create, .lightContrast, .contrast, .named("Say what you need; AI picks and fills a generator"), overPictures),
        .init(.project, .light, .contrast, .named("Files"), overPictures),
        .init(.project, .light, .contrast, .named("Print…"), overPictures),
        .init(.project, .light, .contrast, .named("View in #D"), overPictures),
        .init(.project, .dark, .contrast, .named("Print…"), overPictures),
        .init(.project, .dark, .contrast, .named("View in #D"), overPictures),
        .init(.project, .lightContrast, .contrast, .named("View in #D"), overPictures),
        .init(.platePrepare, .light, .contrast, .named("# object · fits Workshop"), overPictures),
        .init(.platePrepare, .light, .contrast, .named("Twisted Vase"), overPictures),
        .init(.platePrepare, .lightContrast, .contrast, .named("# object · fits Workshop"), overPictures),
        .init(.platePrepare, .lightContrast, .contrast, .named("Twisted Vase"), overPictures),
        .init(.platePreview, .light, .contrast, .named("Sliced · # hr, # min"), overPictures),
        .init(.platePreview, .light, .contrast, .named("Twisted Vase"), overPictures),
        .init(.platePreview, .lightContrast, .contrast, .named("Sliced · # hr, # min"), overPictures),
        .init(.platePreview, .lightContrast, .contrast, .named("Twisted Vase"), overPictures),
        .init(.printer, .light, .contrast, .named("# hr, # min left"), overPictures),
        .init(.printer, .light, .contrast, .named("#%"), overPictures),
        .init(.printer, .light, .contrast, .named("Bed"), overPictures),
        .init(.printer, .light, .contrast, .named("Choose G-code…"), overPictures),
        .init(.printer, .light, .contrast, .named("Fan"), overPictures),
        .init(.printer, .light, .contrast, .named("Hotend"), overPictures),
        .init(.printer, .light, .contrast, .named("Layer # of #\nDone about #:# AM/PM · printer\'s estimate"), overPictures),
        .init(.printer, .light, .contrast, .named("Pause"), overPictures),
        .init(.printer, .light, .contrast, .named("Printing · #%"), overPictures),
        .init(.printer, .light, .contrast, .named("Printing"), overPictures),
        .init(.printer, .light, .contrast, .named("Share a G-code file, save it to Files or an SD card, or upload it to the printer."), overPictures),
        .init(.printer, .light, .contrast, .named("Simulated printer · Simulated (demo mode)"), overPictures),
        .init(.printer, .light, .contrast, .named("Speed"), overPictures),
        .init(.printer, .light, .contrast, .named("Stop Print"), overPictures),
        .init(.printer, .light, .contrast, .named("°C"), overPictures),
        .init(.printer, .dark, .contrast, .named("#%"), overPictures),
        .init(.printer, .dark, .contrast, .named("Bed"), overPictures),
        .init(.printer, .dark, .contrast, .named("Choose G-code…"), overPictures),
        .init(.printer, .dark, .contrast, .named("Fan"), overPictures),
        .init(.printer, .dark, .contrast, .named("Hotend"), overPictures),
        .init(.printer, .dark, .contrast, .named("Layer # of #\nDone about #:# AM/PM · printer\'s estimate"), overPictures),
        .init(.printer, .dark, .contrast, .named("Pause"), overPictures),
        .init(.printer, .dark, .contrast, .named("Printing · #%"), overPictures),
        .init(.printer, .dark, .contrast, .named("Printing"), overPictures),
        .init(.printer, .dark, .contrast, .named("Speed"), overPictures),
        .init(.printer, .dark, .contrast, .named("Stop Print"), overPictures),
        .init(.printer, .dark, .contrast, .named("°C"), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("#%"), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("Choose G-code…"), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("Fan"), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("Layer # of #\nDone about #:# AM/PM · printer\'s estimate"), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("Printing · #%"), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("Share a G-code file, save it to Files or an SD card, or upload it to the printer."), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("Stop Print"), overPictures),
        .init(.printer, .lightContrast, .contrast, .named("°C"), overPictures),
        // Contrast of the print bar and the Demo chip: h3ckman/forge-ios#447
        .init(.discover, .dark, .contrast, .named("Workshop"), printBar),
        .init(.discover, .dark, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.create, .dark, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.discover, .light, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.discover, .lightContrast, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.create, .light, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.library, .light, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.library, .lightContrast, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.project, .light, .contrast, .named("#% · # hr, # min"), printBar),
        .init(.project, .lightContrast, .contrast, .named("#% · # hr, # min"), printBar),
        // Contrast of Library's chips, Select and tile titles: h3ckman/forge-ios#448
        .init(.library, .light, .contrast, .named("Cabinet Knob"), libraryChips),
        .init(.library, .light, .contrast, .named("Calibration Cube"), libraryChips),
        .init(.library, .light, .contrast, .named("Desk Gear"), libraryChips),
        .init(.library, .light, .contrast, .named("Twisted Vase"), libraryChips),
        .init(.library, .light, .contrast, .named("library.kind.all"), libraryChips),
        .init(.library, .light, .contrast, .named("library.kind.captures"), libraryChips),
        .init(.library, .light, .contrast, .named("library.kind.models"), libraryChips),
        .init(.library, .light, .contrast, .named("library.kind.prints"), libraryChips),
        .init(.library, .light, .contrast, .named("library.select"), libraryChips),
        .init(.library, .dark, .contrast, .named("library.kind.all"), libraryChips),
        .init(.library, .dark, .contrast, .named("library.kind.captures"), libraryChips),
        .init(.library, .dark, .contrast, .named("library.kind.models"), libraryChips),
        .init(.library, .dark, .contrast, .named("library.kind.prints"), libraryChips),
        .init(.library, .dark, .contrast, .named("library.select"), libraryChips),
        .init(.library, .lightContrast, .contrast, .named("library.kind.all"), libraryChips),
        .init(.library, .lightContrast, .contrast, .named("library.kind.captures"), libraryChips),
        .init(.library, .lightContrast, .contrast, .named("library.kind.models"), libraryChips),
        .init(.library, .lightContrast, .contrast, .named("library.kind.prints"), libraryChips),
        .init(.library, .lightContrast, .contrast, .named("library.select"), libraryChips),
        // Gray text and the accent as text nearly pass: h3ckman/forge-ios#449
        .init(.project, .dark, .contrast, .named("Model · # kB"), grayAndAccentText),
        .init(.discover, .light, .contrast, .named("Our own models, made to print well"), grayAndAccentText),
        .init(.discover, .light, .contrast, .named("See All"), grayAndAccentText),
        .init(.create, .light, .contrast, .named("Measure a part to make one that fits, or scan an object to copy its shape."), grayAndAccentText),
        .init(.create, .light, .contrast, .named("Parts made from a few settings"), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("#"), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("Appearance"), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("Create"), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("New plates start with this material. A plate can still pick its own, and Printer\'s Loaded Material follows what the printer\'s settings say is loaded."), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("Printers always work in °C and models in millimeters; this changes only what you see."), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("Printing Defaults"), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("The camera and the #D views stay dark."), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("Units"), grayAndAccentText),
        .init(.settings, .light, .contrast, .named("Workshop · Printing · #%"), grayAndAccentText),
        .init(.settings, .lightContrast, .contrast, .named("Workshop · Printing · #%"), grayAndAccentText),
        .init(.project, .light, .contrast, .named("G-code · Workshop · Sliced Mon # · #.# MB"), grayAndAccentText),
        .init(.project, .light, .contrast, .named("G-code"), grayAndAccentText),
        .init(.project, .light, .contrast, .named("Model · # kB"), grayAndAccentText),
        .init(.project, .light, .contrast, .named("Twisted Vase.gcode"), grayAndAccentText),
        .init(.project, .light, .contrast, .named("Twisted Vase.stl · # kB"), grayAndAccentText),
        .init(.project, .light, .contrast, .named("Workshop · Sliced Mon #"), grayAndAccentText),
        .init(.project, .light, .contrast, .named("library.gcode.print"), grayAndAccentText),
        .init(.project, .dark, .contrast, .named("library.gcode.print"), grayAndAccentText),
        .init(.project, .lightContrast, .contrast, .named("G-code · Workshop · Sliced Mon # · #.# MB"), grayAndAccentText),
        .init(.project, .lightContrast, .contrast, .named("Model · # kB"), grayAndAccentText),
        .init(.project, .lightContrast, .contrast, .named("Twisted Vase.gcode"), grayAndAccentText),
        .init(.project, .lightContrast, .contrast, .named("Twisted Vase.stl · # kB"), grayAndAccentText),
        .init(.project, .lightContrast, .contrast, .named("Workshop · Sliced Mon #"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Export G-code"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Filament"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Layers"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("OrcaSlicer #.#.#"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Print time"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Print"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Save to Files or SD Card…"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Share…"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Twisted Vase_orcaslicer-#.#.#_#.#-standard_generic-pla.gcode"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Upload Only"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Works with any printer: copy the file to its SD card or USB stick."), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("Workshop"), grayAndAccentText),
        .init(.printSheet, .light, .contrast, .named("You\'ll check the printer before anything starts."), grayAndAccentText),
        .init(.printSheet, .dark, .contrast, .named("Print"), grayAndAccentText),
        .init(.printSheet, .lightContrast, .contrast, .named("Filament"), grayAndAccentText),
        .init(.printSheet, .lightContrast, .contrast, .named("Layers"), grayAndAccentText),
        .init(.printSheet, .lightContrast, .contrast, .named("OrcaSlicer #.#.#"), grayAndAccentText),
        .init(.printSheet, .lightContrast, .contrast, .named("Print time"), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Cancelled, cause not in the logs"), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Checked #:# AM/PM from the job history."), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Findings"), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Finished"), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Logs"), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Mon #, # at #:# AM/PM"), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Nothing wrong in the printer\'s logs and recent jobs."), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Recent Jobs"), grayAndAccentText),
        .init(.health, .light, .contrast, .named("Thingforge reads these from the printer and checks them on this device. It never changes the printer."), grayAndAccentText),
        .init(.health, .lightContrast, .contrast, .named("Cancelled, cause not in the logs"), grayAndAccentText),
        .init(.health, .lightContrast, .contrast, .named("Checked #:# AM/PM from the job history."), grayAndAccentText),
        .init(.health, .lightContrast, .contrast, .named("Finished"), grayAndAccentText),
        .init(.health, .lightContrast, .contrast, .named("Mon #, # at #:# AM/PM"), grayAndAccentText),
        .init(.health, .lightContrast, .contrast, .named("Nothing wrong in the printer\'s logs and recent jobs."), grayAndAccentText),
        // Dynamic Type the audit says doesn't fully scale: h3ckman/forge-ios#450
        .init(.discover, .light, .dynamicType, .named("#% · # hr, # min"), dynamicType),
        .init(.discover, .light, .dynamicType, .named("Our own models, made to print well"), dynamicType),
        .init(.discover, .light, .dynamicType, .named("See All"), dynamicType),
        .init(.discover, .light, .dynamicType, .named("Thingforge Originals"), dynamicType),
        .init(.discover, .light, .dynamicType, .named("Workshop"), dynamicType),
        .init(.create, .light, .dynamicType, .named("#% · # hr, # min"), dynamicType),
        .init(.create, .light, .dynamicType, .named("Workshop"), dynamicType),
        .init(.library, .light, .dynamicType, .named("# model · not sliced yet"), dynamicType),
        .init(.library, .light, .dynamicType, .named("#% · # hr, # min"), dynamicType),
        .init(.library, .light, .dynamicType, .named("Desk Gear"), dynamicType),
        .init(.library, .light, .dynamicType, .named("Project"), dynamicType),
        .init(.library, .light, .dynamicType, .named("Workshop"), dynamicType),
        .init(.library, .light, .dynamicType, .named("library.select"), dynamicType),
        .init(.project, .light, .dynamicType, .named("#% · # hr, # min"), dynamicType),
        .init(.project, .light, .dynamicType, .named("Files"), dynamicType),
        .init(.project, .light, .dynamicType, .named("Workshop"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("# g"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("# hr, # min"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("#"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Export G-code"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Filament"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Layers"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Print time"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Print"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Save to Files or SD Card…"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Share…"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Upload Only"), dynamicType),
        .init(.printSheet, .light, .dynamicType, .named("Workshop"), dynamicType),
        .init(.printer, .light, .dynamicType, .named("# hr, # min left"), dynamicType),
        .init(.printer, .light, .dynamicType, .named("Pause"), dynamicType),
        .init(.printer, .light, .dynamicType, .named("Printing · #%"), dynamicType),
        .init(.printer, .light, .dynamicType, .named("Printing"), dynamicType),
        .init(.printer, .light, .dynamicType, .named("Stop Print"), dynamicType),
        .init(.health, .light, .dynamicType, .named("Thingforge reads these from the printer and checks them on this device. It never changes the printer."), dynamicType),
        // Text clipped, and one small hit area: h3ckman/forge-ios#451
        .init(.discover, .light, .textClipped, .named("Hubble Space Telescope"), clippedText),
        .init(.discover, .light, .textClipped, .named("Mars # rover wheel"), clippedText),
        .init(.discover, .light, .textClipped, .named("NASA"), clippedText),
        .init(.discover, .light, .textClipped, .named("NASA/JPL-Caltech"), clippedText),
        .init(.discover, .light, .textClipped, .named("Perseverance\'s wheel and the tube it seals rock samples in, from the files NASA\'s engineers share."), clippedText),
        .init(.discover, .light, .textClipped, .unnamed(message: "Text clipped", atMost: 3), clippedText),
        .init(.library, .light, .textClipped, .named("# model · not sliced yet · # scan"), clippedText),
        .init(.library, .light, .textClipped, .named("# model · not sliced yet"), clippedText),
        .init(.library, .light, .textClipped, .named("Search Library"), clippedText),
        .init(.project, .light, .textClipped, .named("View in #D"), clippedText),
        .init(.printSheet, .light, .textClipped, .named("Save to Files or SD Card…"), clippedText),
        .init(.printSheet, .light, .textClipped, .named("Share…"), clippedText),
        .init(.printSheet, .light, .textClipped, .named("Upload Only"), clippedText),
        .init(.printer, .light, .hitRegion, .named("Workshop"), clippedText),
        .init(.printer, .light, .textClipped, .named("# hr, # min left"), clippedText),
    ]

    /// The entry that accepts a finding: of `type`, on `screen` in `look`, about the element named
    /// `element` (nil when it's gone) with the audit's `message`.
    static func entry(for type: XCUIAccessibilityAuditType, element: String?, message: String,
                      on screen: Screen, in look: Look) -> Int? {
        entries.firstIndex { entry in
            guard entry.screen == screen, entry.look == look, entry.type == type else { return false }
            switch (entry.element, element) {
            case (.named(let name), let element?): return name == element
            case (.unnamed(let accepted, _), nil): return accepted == message
            default: return false
            }
        }
    }

    /// A label or id with its live values masked: digits as `#`, month names as `Mon`, and AM
    /// or PM as `AM/PM`, so "Printing · 63%" is always "Printing · #%". It still names one
    /// element; only the numbers and dates in it are left out.
    static func name(_ text: String) -> String {
        text.replacing(/[0-9]+/, with: "#")
            .replacing(/\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\b/, with: "Mon")
            // Times put a narrow no-break space before AM and PM.
            .replacing(/(AM|PM)(?!\w)/, with: "AM/PM")
    }
}
