// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// Starter pattern 18: Siri cards and the places around Siri. Every card sits on SiriStage's plain
// surface; nothing of Siri's own interface is drawn. The Live Activity and the Control Center
// control are native Glance entries already (`native.live-activity`, `native.control-center`).

private let siriRules = [28, 32, 35, 36, 41, 42, 43, 44]
private let siriMotion: LocalizedStringResource = """
    Siri brings the card in and out with its own motion. Inside it, numbers roll in place \
    (numericText) and the state's symbol moves as it does everywhere else; with Reduce Motion they change at once.
    """

extension IdentityPatternEntries {
    static let siriPrintStatus = GalleryEntry(
        id: "kit.siri-print-status", name: "Siri: Print Status",
        summary: "\"How's my print?\": the state, progress in a capacity gauge, the time left as the answer, and the heaters.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("printing", "Printing"), Variant("heating", "Heating"), Variant("paused", "Paused"),
                   Variant("finished", "Finished"), Variant("failed", "Failed"), Variant("idle", "Idle"),
                   Variant("offline", "Offline"), Variant("several", "Several Printers")],
        controls: [SiriLook.control, .toggle("still", "Camera still"), .textLength],
        rules: siriRules,
        builtFrom: ["PrintStatusSnippet", "PrintersSnippet", "SnippetHeader", "Gauge", ".gaugeStyle(.accessoryCircularCapacity)",
                    "PrinterStateBadge", "PrinterStateSymbol", "HeatScale", "IdentityBadge", "ViewThatFits"],
        usedIn: ["Siri (Get Print Status intent)", "Shortcuts", "Spotlight's App Shortcuts"],
        whenToUse: "Answering a question about one printer's print, or about every printer at once. The printer's own color and badge say which one, so \"it\" is never ambiguous.",
        whenNotToUse: "A live view that updates for minutes: that's the Live Activity. Never Siri's own interface, buttons or platter.",
        motion: siriMotion,
        snippet: """
        PrintStatusSnippet(PrintStatus(printer: Text(printer.name), color: touch.color, state: .printing,
                                       job: Text(job.name), progress: 0.42, headline: Text("1 hr 12 min left"),
                                       detail: Text("Layer 84 of 200"), nozzle: Text("215 °C"), bed: Text("60 °C"),
                                       nozzleHeat: 0.8, bedHeat: 0.4)) {
            CameraStill(printer)
        }
        """,
        stage: .inline(minHeight: 420), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            if context.variant == "several" {
                PrintersSnippet(context.printers.prefix(5).map { SiriSamples.status($0, context: context) })
            } else {
                let status = SiriSamples.status(for: context.variant, context: context)
                PrintStatusSnippet(status) {
                    if context.flag("still"), status.state != .offline, status.state != .idle {
                        SampleStill(moment: status.state == .done ? 60 : PrintFeed.stillMoment)
                    }
                }
            }
        }
    }

    static let siriConfirmation = GalleryEntry(
        id: "kit.siri-confirmation", name: "Siri: Confirmation",
        summary: "\"Pause it\": what will happen, to which printer, before Siri asks you to confirm.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("pause", "Pause"), Variant("resume", "Resume", note: "Resuming moves the printer, so it always confirms."),
                   Variant("cancel", "Cancel", note: "Destructive: red, with its symbol, and it says what's lost."),
                   Variant("preheat", "Preheat", note: "Heats the printer, so only at home unless Face ID allows it.")],
        controls: [SiriLook.control, .toggle("away", "Away from home"), .textLength],
        rules: [21] + siriRules,
        builtFrom: ["ConfirmationSnippet", "PrintStatusSnippet", "IdentityDot", "Label", "requestConfirmation(…, snippetIntent:)"],
        usedIn: ["Siri (Pause, Resume, Cancel and Preheat intents)", "Shortcuts"],
        whenToUse: "Before any action that changes a printer: pause, resume (it moves), cancel (it can't be undone) and preheat (it heats). Away from home, the card says Face ID is needed.",
        whenNotToUse: "Questions, which answer at once. Never draw Siri's Confirm and Cancel: the buttons under this stage only stand in for them.",
        motion: "The confirmation gives way to the result card (paused, canceled, heating) with the numbers rolling in. With Reduce Motion it cross-fades.",
        snippet: """
        try await requestConfirmation(actionName: .pause, snippetIntent: PauseConfirmation(printer: printer))
        // PauseConfirmation's view:
        ConfirmationSnippet(title: Text("Pause the print?"), message: Text("…"), systemImage: "pause.circle.fill",
                            printer: Text(printer.name), color: touch.color,
                            consequences: [Text("The nozzle stays at 215 °C")], needsAuthentication: isAway)
        """,
        stage: .inline(minHeight: 460), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriConfirmationStage(context: context)
    }

    static let siriSearchResults = GalleryEntry(
        id: "kit.siri-search-results", name: "Siri: Search Results",
        summary: "\"Find a spool holder\": results marked for fitting your printer and for their license.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("three", "Three Results"), Variant("one", "One Result"), Variant("none", "No Results")],
        controls: [SiriLook.control, .textLength],
        rules: siriRules,
        builtFrom: ["SearchResultsSnippet", "IconTile", "FlowLayout", "ContentUnavailableView.search(text:)", "Label"],
        usedIn: ["Siri (Find Models intent)", "Shortcuts"],
        whenToUse: "Showing a few models found by voice. Each says where it's from, its license (forge D-33) and whether it fits one of your printers.",
        whenNotToUse: "Browsing: more than three results open Discover instead.",
        motion: siriMotion,
        snippet: """
        SearchResultsSnippet(query: "spool holder", results: results.prefix(3).map {
            SnippetResult(id: $0.id, name: Text($0.name), source: Text($0.source), license: Text($0.license),
                          fits: $0.fits.map { Text("Fits \\($0)") }, color: $0.color, systemImage: $0.symbol)
        })
        """,
        stage: .inline(minHeight: 380), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            SearchResultsSnippet(query: context.text("spool holder"), results: SiriSamples.results(context))
        }
    }

    static let siriMakePart = GalleryEntry(
        id: "kit.siri-make-part", name: "Siri: Make a Part",
        summary: "\"Make a 40 mm hook\": the generator's preview, its size, its settings, and Open on the Plate.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("hook", "Wall Hook"), Variant("box", "Box with Lid")],
        controls: [SiriLook.control, .textLength],
        rules: siriRules,
        builtFrom: ["MakePartSnippet", "Button(intent:)", "Grid", ".actionButton(.primary, fillsWidth: true)", "Canvas (the sample preview)"],
        usedIn: ["Siri (Make a Part intent)", "Shortcuts", "Create's generators"],
        whenToUse: "The result of a generator run by voice: enough to judge it, and one button to carry on in the app.",
        whenNotToUse: "Editing: settings change in the app, not in the card.",
        motion: siriMotion,
        snippet: """
        MakePartSnippet(name: Text("Wall hook"), size: Text("40 × 18 × 52 mm"),
                        settings: [(Text("Load"), Text("2 kg")), (Text("Screw"), Text("M4 countersunk"))]) {
            Button(intent: OpenOnPlateIntent(part: part)) {
                Label("Open on the Plate", systemImage: "square.on.square.dashed")
            }
        } preview: {
            PartPreview(part)
        }
        """,
        stage: .inline(minHeight: 520), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            let box = context.variant == "box"
            MakePartSnippet(
                name: Text(context.text(box ? "Box with lid" : "Wall hook", long: box ? "Box with a sliding lid for M3 screws" : "Wall hook for a 2 kg spool")),
                size: Text(box ? "\(context.length(60, fractionDigits: 0)) × \(context.length(40, fractionDigits: 0)) × \(context.length(30, fractionDigits: 0))"
                               : "\(context.length(40, fractionDigits: 0)) × \(context.length(18, fractionDigits: 0)) × \(context.length(52, fractionDigits: 0))"),
                settings: box
                    ? [(Text(context.text("Walls")), Text(context.length(1.6))), (Text(context.text("Lid")), Text(context.text("Sliding"))),
                       (Text(context.text("Dividers")), Text(context.text("3")))]
                    : [(Text(context.text("Load")), Text(context.text("2 kg"))), (Text(context.text("Screw")), Text(context.text("M4 countersunk"))),
                       (Text(context.text("Material")), Text(context.text("PETG")))]
            ) {
                Button {} label: {
                    Label(context.text("Open on the Plate"), systemImage: "square.on.square.dashed")
                }
            } preview: {
                PartPreview(box: box)
            }
        }
    }

    static let siriSliceResult = GalleryEntry(
        id: "kit.siri-slice-result", name: "Siri: Slice Result",
        summary: "Time, grams and layers as three big numbers; with warnings; with several plates.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("plain", "Ready"), Variant("warnings", "With Warnings"), Variant("plates", "Several Plates")],
        controls: [SiriLook.control, .textLength],
        rules: siriRules,
        builtFrom: ["SliceResultSnippet", "ViewThatFits", "LabeledContent", "Label", ".symbolRenderingMode(.multicolor)"],
        usedIn: ["Siri (Slice intent)", "Shortcuts"],
        whenToUse: "After slicing by voice: the three numbers people ask about first, then anything worth a look before printing.",
        whenNotToUse: "The full slice summary with settings: that's the app's slice page.",
        motion: siriMotion,
        snippet: """
        SliceResultSnippet(title: Text("Gridfinity bin"), time: Text("1 hr 36 min"), grams: Text("42 g"),
                           layers: Text("240"), warnings: [Text("Overhangs past 60° on 2 faces")])
        """,
        stage: .inline(minHeight: 340), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            let plates = context.variant == "plates"
            SliceResultSnippet(
                title: Text(context.text(plates ? "Desk organizer" : "Gridfinity bin", long: plates ? "Desk organizer, three plates" : "Gridfinity bin, 2 × 3 with a label lip")),
                time: Text(context.text(plates ? "5 hr 10 min" : "1 hr 36 min")),
                grams: Text(context.text(plates ? "164 g" : "42 g")),
                layers: Text(context.number(plates ? 615 : 240)),
                warnings: context.variant == "warnings"
                    ? [Text(context.text("Overhangs past 60° on 2 faces")), Text(context.text("Needs 0.6 m more PLA than the spool has"))]
                    : [],
                plates: plates
                    ? [SlicedPlate(id: 1, name: Text(context.text("Trays")), time: Text(context.text("2 hr 4 min")), grams: Text(context.text("71 g"))),
                       SlicedPlate(id: 2, name: Text(context.text("Pen cups")), time: Text(context.text("1 hr 52 min")), grams: Text(context.text("58 g"))),
                       SlicedPlate(id: 3, name: Text(context.text("Lids")), time: Text(context.text("1 hr 14 min")), grams: Text(context.text("35 g")))]
                    : []
            )
        }
    }

    static let siriSpools = GalleryEntry(
        id: "kit.siri-spools", name: "Siri: Spools",
        summary: "\"How much PLA have I got?\": grams left in a gauge, color and material, and a low-stock warning.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("several", "Several"), Variant("one", "One Spool"), Variant("low", "Low Stock")],
        controls: [SiriLook.control, .textLength],
        rules: siriRules,
        builtFrom: ["SpoolsSnippet", "Gauge", ".gaugeStyle(.linearCapacity)", "Label"],
        usedIn: ["Siri (Spools intent)", "Shortcuts"],
        whenToUse: "Answering what's on hand, before a print or a shopping trip. A spool running low says so in words as well as orange (rule 42).",
        whenNotToUse: "Managing spools: that's the app's filament library.",
        motion: siriMotion,
        snippet: """
        SpoolsSnippet(spools.map { SnippetSpool(id: $0.id, name: Text($0.name), material: Text($0.material),
                                                color: $0.color, remaining: $0.remaining, grams: Text("\\($0.grams) g")) })
        """,
        stage: .inline(minHeight: 340), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            SpoolsSnippet(SiriSamples.spools(context))
        }
    }

    static let siriCamera = GalleryEntry(
        id: "kit.siri-camera", name: "Siri: Camera",
        summary: "A still marked with its age, or where to see a camera that only streams live.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("still", "Still"), Variant("homekit", "No Stills", note: "Home cameras give no stills to an intent: the card says where to watch.")],
        controls: [SiriLook.control, .textLength],
        rules: siriRules,
        builtFrom: ["CameraSnippet", "PrintFeed (sample still)", "ContentUnavailableView"],
        usedIn: ["Siri (Show Camera intent)", "Shortcuts"],
        whenToUse: "Showing what the printer looks like right now, with how old the picture is.",
        whenNotToUse: "Watching: live video is the app's camera view.",
        motion: siriMotion,
        snippet: """
        CameraSnippet(printer: Text(printer.name), color: touch.color, age: Text("Taken 3 s ago")) {
            Image(uiImage: still)
        }
        """,
        stage: .inline(minHeight: 380), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            let printer = Samples.printers[0]
            CameraSnippet(printer: Text(context.text(printer.name)), color: Samples.touch(for: printer).color,
                          age: context.variant == "homekit" ? nil : Text(context.text("Taken 3 s ago"))) {
                PrintFeed(subject: .tower, lighting: .warm, moment: PrintFeed.stillMoment, label: "CAM 1")
            }
        }
    }

    static let siriWhyFailed = GalleryEntry(
        id: "kit.siri-why-failed", name: "Siri: Why It Failed",
        summary: "\"Why did it fail?\": the likely cause, the evidence, and what to try next.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("thermal", "Thermal Runaway"), Variant("adhesion", "Lifted Off the Bed", note: "Explained by a model on this device, so it carries the AI mark (rule 28).")],
        controls: [SiriLook.control, .textLength],
        rules: siriRules,
        builtFrom: ["FailureSnippet", "PrinterStateBadge", "PrintFeed (sample still)", "Label"],
        usedIn: ["Siri (Explain Failure intent)", "A failed print's page"],
        whenToUse: "After a print stops on its own: one likely cause, the log line or still that shows it, and steps in order.",
        whenNotToUse: "A print someone canceled, or a cause nobody can tell: say so plainly instead of guessing.",
        motion: siriMotion,
        snippet: """
        FailureSnippet(printer: Text(printer.name), cause: Text("The nozzle heater stopped keeping up"),
                       logLine: "!! Heater extruder not heating at expected rate", steps: steps) {
            Image(uiImage: lastStill)
        }
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            let printer = Samples.printers[1]
            let adhesion = context.variant == "adhesion"
            FailureSnippet(
                printer: Text(context.text(printer.name)), color: Samples.touch(for: printer).color,
                cause: Text(context.text(adhesion ? "The part lifted off the bed" : "The nozzle heater stopped keeping up",
                                         long: adhesion ? "The part's corners lifted off the bed and it was knocked loose at layer 41"
                                                        : "The nozzle heater stopped keeping up and the printer shut down to stay safe")),
                caption: adhesion ? Text(context.text("AI · explained on this device")) : nil,
                logLine: adhesion ? nil : "!! Heater extruder not heating at expected rate",
                steps: adhesion
                    ? [Text(context.text("Clean the bed with dish soap and water")), Text(context.text("Add a brim of 5 mm")),
                       Text(context.text("Raise the bed to \(context.temperature(65))"))]
                    : [Text(context.text("Check the heater cartridge's wires at the hot end")),
                       Text(context.text("Fit the silicone sock back over the block")), Text(context.text("Run a PID tune before printing again"))]
            ) {
                if adhesion {
                    PrintFeed(subject: .bin, lighting: .cool, moment: 22, showsTimestamp: false)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: Tokens.Size.thumbnail * 3)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                        .accessibilityLabel(Text(context.text("Last still: the part lifted at one corner")))
                }
            }
        }
    }

    static let siriErrors = GalleryEntry(
        id: "kit.siri-errors", name: "Siri: Errors",
        summary: "When Siri can't do it: what's wrong in a sentence, and the one thing that helps.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("unreachable", "Printer Unreachable"), Variant("tailscale", "Away Without Tailscale"),
                   Variant("app", "Needs the App"), Variant("locked", "Phone Locked")],
        controls: [SiriLook.control, .textLength],
        rules: [22] + siriRules,
        builtFrom: ["SnippetMessage", "Button(intent:)", ".actionButton(.secondary, fillsWidth: true)", "Label"],
        usedIn: ["Siri (every printer intent)", "Shortcuts"],
        whenToUse: "Any intent that can't go ahead. The words work read aloud, too, since Siri may speak them without the card.",
        whenNotToUse: "Long troubleshooting: the button opens the app's own help.",
        motion: siriMotion,
        snippet: """
        SnippetMessage(title: Text("Can't reach Ender 3 Pro"), message: Text("…"), systemImage: "wifi.exclamationmark") {
            Button("Open Thingforge", intent: OpenPrinterIntent(printer: printer))
        }
        """,
        stage: .inline(minHeight: 260), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            let name = context.text(Samples.printers[0].name)
            switch context.variant {
            case "tailscale":
                SnippetMessage(title: Text(context.text("You're away from home")),
                               message: Text(context.text("\(name) is only on your home network. Turn on Tailscale to reach it from here.")),
                               systemImage: "network.slash") {
                    Button(context.text("Open Tailscale")) {}
                }
            case "app":
                SnippetMessage(title: Text(context.text("This needs Thingforge open")),
                               message: Text(context.text("Starting a print checks the plate with you first, in the app.")),
                               systemImage: "arrow.up.forward.app") {
                    Button(context.text("Open Thingforge")) {}
                }
            case "locked":
                SnippetMessage(title: Text(context.text("Unlock your iPhone first")),
                               message: Text(context.text("Siri can't pause or heat a printer while your iPhone is locked.")),
                               systemImage: "lock.fill")
            default:
                SnippetMessage(title: Text(context.text("Can't reach \(name)")),
                               message: Text(context.text("It didn't answer on your network. Check that it's on and connected.")),
                               systemImage: "wifi.exclamationmark") {
                    Button(context.text("Open Thingforge")) {}
                }
            }
        }
    }

    static let spotlightItems = GalleryEntry(
        id: "kit.spotlight-items", name: "Spotlight Items",
        summary: "What Thingforge gives Spotlight for printers, models and projects: a thumbnail, a title and a line.",
        group: .glance, layer: .pattern, status: .needsReview,
        variants: [Variant("printers", "Printers"), Variant("models", "Models"), Variant("projects", "Projects")],
        states: [.full, .empty],
        controls: [SiriLook.control, .textLength],
        rules: [32, 36, 42, 44],
        builtFrom: ["IndexedEntity", "CSSearchableItemAttributeSet", "IdentityBadge", "IconTile", "LabeledContent",
                    "CardRows"],
        usedIn: ["Spotlight", "Siri suggestions"],
        whenToUse: "Checking what each indexed item says before it reaches Spotlight: the thumbnail is the printer's badge in its color, or the model's tile.",
        whenNotToUse: "Spotlight draws its own rows; this shows our data, not Spotlight's interface.",
        motion: "None of ours: Spotlight shows the rows.",
        snippet: """
        struct PrinterEntity: IndexedEntity {
            var attributeSet: CSSearchableItemAttributeSet {
                let set = defaultAttributeSet
                set.contentDescription = "Printing · 42% · 1 hr 12 min left"
                set.thumbnailData = badgePNG(touch)
                return set
            }
        }
        """,
        stage: .inline(minHeight: 300), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            SpotlightItems(context: context)
        }
    }

    static let appShortcuts = GalleryEntry(
        id: "kit.app-shortcuts", name: "App Shortcuts",
        summary: "The things people can say from the first launch, each with its symbol and phrases.",
        group: .glance, layer: .pattern, status: .needsReview,
        controls: [SiriLook.control, .textLength],
        rules: [29, 36, 44],
        builtFrom: ["AppShortcutsProvider", "AppShortcut(intent:phrases:shortTitle:systemImageName:)", "CardRows", "IconTile", "Label"],
        usedIn: ["Siri", "Spotlight", "Shortcuts", "the Action button"],
        whenToUse: "Reviewing our App Shortcuts together: one per thing people ask most, each phrase naming the app.",
        whenNotToUse: "The Shortcuts app's own tiles, which iOS draws from these.",
        motion: "None of ours.",
        snippet: """
        struct ThingforgeShortcuts: AppShortcutsProvider {
            static var appShortcuts: [AppShortcut] {
                AppShortcut(intent: PrintStatusIntent(), phrases: ["How's my print in \\(.applicationName)"],
                            shortTitle: "Print Status", systemImageName: "printer.fill")
            }
        }
        """,
        stage: .inline(minHeight: 360), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SiriStage(context: context) {
            AppShortcutList(context: context)
        }
    }
}

// MARK: - Samples

enum SiriSamples {
    static func status(for variant: String, context: EntryContext) -> PrintStatus {
        let printer = Samples.printers[0]
        let touch = Samples.touch(for: printer)
        let name = Text(context.text(printer.name, long: "\(printer.name) in the workshop"))
        let job = Text(context.text("Temperature tower", long: "Temperature tower, PETG, 0.2 mm layers"))
        switch variant {
        case "heating":
            return PrintStatus(printer: name, color: touch.color, symbol: touch.symbol, state: .heating, job: job, progress: 0.62,
                               headline: Text(context.text("Heating, about 2 min")),
                               detail: Text(context.text("Nozzle to \(context.temperature(215))")),
                               nozzle: Text(context.temperature(148)), bed: Text(context.temperature(58)), nozzleHeat: 0.6, bedHeat: 0.45)
        case "paused":
            return PrintStatus(printer: name, color: touch.color, symbol: touch.symbol, state: .paused, job: job, progress: 0.42,
                               headline: Text(context.text("Paused at layer 84")),
                               detail: Text(context.text("Nozzle kept at \(context.temperature(215))")),
                               nozzle: Text(context.temperature(215)), bed: Text(context.temperature(60)), nozzleHeat: 0.8, bedHeat: 0.4)
        case "finished":
            return PrintStatus(printer: name, color: touch.color, symbol: touch.symbol, state: .done, job: job, progress: 1,
                               headline: Text(context.text("Finished at 4:12 PM")),
                               detail: Text(context.text("1 hr 52 min · 31 g PETG")),
                               nozzle: Text(context.temperature(41)), bed: Text(context.temperature(38)), nozzleHeat: 0.1, bedHeat: 0.1)
        case "failed":
            return PrintStatus(printer: name, color: touch.color, symbol: touch.symbol, state: .error, job: job, progress: 0.31,
                               headline: Text(context.text("Stopped at layer 62")),
                               message: Text(context.text("Heater not heating at the expected rate. Ask \"Why did it fail?\"")))
        case "idle":
            return PrintStatus(printer: name, color: touch.color, symbol: touch.symbol, state: .idle,
                               headline: Text(context.text("Ready to print")),
                               detail: Text(context.text("Last print: Benchy, yesterday")),
                               nozzle: Text(context.temperature(24)), bed: Text(context.temperature(23)))
        case "offline":
            return PrintStatus(printer: name, color: touch.color, symbol: touch.symbol, state: .offline,
                               headline: Text(context.text("Not connected")),
                               message: Text(context.text("Last seen 25 min ago, printing at 38%.")))
        default:
            return PrintStatus(printer: name, color: touch.color, symbol: touch.symbol, state: .printing, job: job, progress: 0.42,
                               headline: Text(context.text("1 hr 12 min left")),
                               detail: Text(context.text("Layer 84 of 200 · done at 4:12 PM")),
                               nozzle: Text(context.temperature(215)), bed: Text(context.temperature(60)), nozzleHeat: 0.8, bedHeat: 0.4)
        }
    }

    /// One sample printer, as the several-printers card lists it.
    static func status(_ printer: Samples.Printer, context: EntryContext) -> PrintStatus {
        let touch = Samples.touch(for: printer)
        let headline: String = switch printer.state {
        case .printing, .paused: "\(Int(printer.progress * 100))% · \(printer.minutesLeft ?? 0) min left"
        case .heating: "Heating to \(context.temperature(Double(printer.nozzle)))"
        case .idle: "Ready"
        case .done: "Finished"
        case .error: "Stopped"
        case .offline: "Not connected"
        }
        return PrintStatus(printer: Text(context.text(printer.name)), color: touch.color, symbol: touch.symbol,
                           state: printer.badgeState, progress: printer.progress, headline: Text(context.text(headline)))
    }

    static func results(_ context: EntryContext) -> [SnippetResult] {
        let all = [
            SnippetResult(id: "holder", name: Text(context.text("Wall spool holder", long: "Wall spool holder with a bearing hub")),
                          source: Text(context.text("Printables · Sample maker")), license: Text(verbatim: "CC BY 4.0"),
                          fits: Text(context.text("Fits Ender 3 Pro")), color: .orange, systemImage: "circle.circle.fill"),
            SnippetResult(id: "bearing", name: Text(context.text("Bearing spool roller")),
                          source: Text(context.text("Thingiverse · Workshop sample")), license: Text(verbatim: "CC BY-SA 4.0"),
                          fits: Text(context.text("Fits all your printers")), color: .teal, systemImage: "gearshape.2.fill"),
            SnippetResult(id: "rack", name: Text(context.text("Six-spool rack")),
                          source: Text(context.text("MakerWorld · Sample maker")), license: Text(verbatim: "CC BY-NC 4.0"),
                          fits: nil, color: .indigo, systemImage: "square.grid.3x2.fill"),
        ]
        switch context.variant {
        case "none": return []
        case "one": return Array(all.prefix(1))
        default: return all
        }
    }

    static func spools(_ context: EntryContext) -> [SnippetSpool] {
        let filaments = Samples.filaments
        let chosen: [Samples.Filament] = switch context.variant {
        case "one": [filaments[0]]
        case "low": [filaments[3], filaments[1]]
        default: [filaments[0], filaments[3], filaments[4]]
        }
        return chosen.map { filament in
            SnippetSpool(id: filament.id, name: Text(context.text(filament.name)), material: Text(filament.material),
                         color: filament.color, remaining: filament.remaining,
                         grams: Text(context.text("\(Int(filament.remaining * 1000)) g left")))
        }
    }
}

// MARK: - Stages

private struct SiriConfirmationStage: View {
    let context: EntryContext
    @State private var answered: Bool?

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            SiriStage(context: context) {
                switch answered {
                case true?: PrintStatusSnippet(SiriSamples.status(for: result, context: context))
                case false?: SnippetMessage(title: Text(context.text("Okay, I won't")), message: Text(context.text("Nothing changed on \(printerName).")),
                                            systemImage: "hand.raised.fill")
                case nil: confirmation
                }
            }
            .paced(value: answered)
            if answered == nil {
                SiriAnswerBar(context: context, confirm: confirmWord, isDestructive: context.variant == "cancel",
                              onConfirm: { answered = true }, onCancel: { answered = false })
            } else {
                Button(context.text("Ask Again"), systemImage: "arrow.counterclockwise") { answered = nil }
                    .actionButton(.secondary)
            }
        }
        .onChange(of: context.variant) { answered = nil }
    }

    private var printer: Samples.Printer { Samples.printers[0] }
    private var printerName: String { context.text(printer.name) }

    private var result: String {
        switch context.variant {
        case "resume": "printing"
        case "cancel": "idle"
        case "preheat": "heating"
        default: "paused"
        }
    }

    private var confirmWord: String {
        switch context.variant {
        case "resume": "Resume"
        case "cancel": "Cancel Print"
        case "preheat": "Preheat"
        default: "Pause"
        }
    }

    private var confirmation: ConfirmationSnippet {
        let touch = Samples.touch(for: printer)
        let away = context.flag("away")
        let name = Text(printerName)
        switch context.variant {
        case "resume":
            return ConfirmationSnippet(title: Text(context.text("Resume the print?")),
                                       message: Text(context.text("The print head moves back to layer 84 and carries on.")),
                                       systemImage: "play.circle.fill", printer: name, color: touch.color,
                                       consequences: [Text(context.text("Keep hands clear of the printer"))], needsAuthentication: away)
        case "cancel":
            return ConfirmationSnippet(title: Text(context.text("Cancel the print?")),
                                       message: Text(context.text("Temperature tower stops for good at 42%. It can't be resumed.")),
                                       systemImage: "xmark.octagon.fill", isDestructive: true, printer: name, color: touch.color,
                                       consequences: [Text(context.text("The heaters turn off")), Text(context.text("About 13 g of PETG is left on the bed"))],
                                       needsAuthentication: away)
        case "preheat":
            return ConfirmationSnippet(title: Text(context.text("Preheat for PETG?")),
                                       message: Text(context.text("Heats the nozzle to \(context.temperature(235)) and the bed to \(context.temperature(80)).")),
                                       systemImage: "flame.fill", printer: name, color: touch.color,
                                       consequences: [Text(context.text("Turns off after 30 min if nothing prints"))], needsAuthentication: away)
        default:
            return ConfirmationSnippet(title: Text(context.text("Pause the print?")),
                                       message: Text(context.text("Temperature tower pauses after the current layer; the head parks at the back.")),
                                       systemImage: "pause.circle.fill", printer: name, color: touch.color,
                                       consequences: [Text(context.text("The nozzle stays at \(context.temperature(215))"))], needsAuthentication: away)
        }
    }
}

/// The sample preview a generator shows: a part drawn from its own outline, lit like a render.
private struct PartPreview: View {
    let box: Bool
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let shade = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [tintColor.mix(with: .white, by: 0.25), tintColor.mix(with: .black, by: 0.3)]),
                startPoint: CGPoint(x: c.x - s / 3, y: c.y - s / 3), endPoint: CGPoint(x: c.x + s / 3, y: c.y + s / 3))
            if box {
                let w = s * 0.62, h = s * 0.3, d = s * 0.22
                var front = Path(), top = Path(), side = Path()
                let o = CGPoint(x: c.x - w / 2 - d / 4, y: c.y - h / 4)
                front.addRect(CGRect(x: o.x, y: o.y, width: w, height: h))
                top.addLines([o, CGPoint(x: o.x + d / 2, y: o.y - d / 2), CGPoint(x: o.x + w + d / 2, y: o.y - d / 2), CGPoint(x: o.x + w, y: o.y)])
                side.addLines([CGPoint(x: o.x + w, y: o.y), CGPoint(x: o.x + w + d / 2, y: o.y - d / 2),
                               CGPoint(x: o.x + w + d / 2, y: o.y + h - d / 2), CGPoint(x: o.x + w, y: o.y + h)])
                ctx.fill(front, with: shade)
                ctx.fill(top, with: .color(tintColor.mix(with: .white, by: 0.45)))
                ctx.fill(side, with: .color(tintColor.mix(with: .black, by: 0.4)))
                for i in 1...2 {
                    var divider = Path()
                    let x = o.x + w * Double(i) / 3
                    divider.move(to: CGPoint(x: x, y: o.y))
                    divider.addLine(to: CGPoint(x: x + d / 2, y: o.y - d / 2))
                    ctx.stroke(divider, with: .color(.black.opacity(0.25)), lineWidth: 1.5)
                }
            } else {
                var hook = Path()
                hook.move(to: CGPoint(x: c.x - s * 0.08, y: c.y - s * 0.34))
                hook.addLine(to: CGPoint(x: c.x - s * 0.08, y: c.y + s * 0.12))
                hook.addArc(center: CGPoint(x: c.x + s * 0.06, y: c.y + s * 0.12), radius: s * 0.14,
                            startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                hook.addLine(to: CGPoint(x: c.x + s * 0.2, y: c.y + s * 0.02))
                ctx.stroke(hook, with: .color(.black.opacity(0.18)),
                           style: StrokeStyle(lineWidth: s * 0.11, lineCap: .round, lineJoin: .round))
                ctx.stroke(hook, with: shade, style: StrokeStyle(lineWidth: s * 0.09, lineCap: .round, lineJoin: .round))
                let plate = CGRect(x: c.x - s * 0.15, y: c.y - s * 0.4, width: s * 0.14, height: s * 0.26)
                ctx.fill(Path(roundedRect: plate, cornerRadius: s * 0.03), with: shade)
                ctx.fill(Path(ellipseIn: CGRect(x: plate.midX - s * 0.02, y: plate.minY + s * 0.05, width: s * 0.04, height: s * 0.04)),
                         with: .color(.black.opacity(0.4)))
            }
        }
        .frame(height: Tokens.Size.thumbnail * 3)
        .accessibilityLabel(Text(box ? "Preview of the box" : "Preview of the hook"))
    }
}

/// Indexed items as Spotlight receives them: thumbnail, title and description.
private struct SpotlightItems: View {
    let context: EntryContext

    var body: some View {
        SnippetCard {
            if context.state == .empty {
                ContentUnavailableView(context.text("Nothing Indexed Yet"), systemImage: "magnifyingglass",
                                       description: Text(context.text("Printers, models and projects appear in Spotlight once they're added.")))
            } else {
                CardRows(spacing: Tokens.Spacing.m) { rows }
            }
        }
    }

    private static let projects: [(name: String, detail: String, symbol: String, color: Color)] = [
        ("Desk organizer", "3 plates · sliced yesterday", "tray.2.fill", .teal),
        ("Dragon miniatures", "12 models · Desk P1S", "theatermasks.fill", .purple),
        ("Workshop fixes", "5 models · 2 printed", "wrench.and.screwdriver.fill", .orange),
    ]

    @ViewBuilder private var rows: some View {
        switch context.variant {
        case "models":
            ForEach(Samples.models.prefix(4)) { model in
                row(IconTile(systemImage: model.systemImage, color: model.color), title: context.text(model.name),
                    detail: context.text("\(model.material) · \(model.grams) g · \(model.license)"))
            }
        case "projects":
            ForEach(Self.projects, id: \.name) { project in
                row(IconTile(systemImage: project.symbol, color: project.color), title: context.text(project.name),
                    detail: context.text(project.detail))
            }
        default:
            ForEach(Samples.printers.prefix(4)) { printer in
                row(IdentityBadge(Samples.touch(for: printer), size: .regular), title: context.text(printer.name),
                    detail: context.text("\(printer.badgeState.title) · \(printer.model)"))
            }
        }
    }

    private func row(_ thumbnail: some View, title: String, detail: String) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            thumbnail
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Our App Shortcuts, each with its symbol, short title and the phrases that start it.
private struct AppShortcutList: View {
    let context: EntryContext

    private let shortcuts: [(title: String, symbol: String, color: Color, phrases: [String])] = [
        ("Print Status", "printer.fill", .orange, ["How's my print in Thingforge", "Thingforge print status"]),
        ("Pause Print", "pause.circle.fill", .yellow, ["Pause my print in Thingforge"]),
        ("Find Models", "magnifyingglass", .blue, ["Find a spool holder in Thingforge", "Search Thingforge"]),
        ("Make a Part", "wand.and.sparkles", .purple, ["Make a 40 mm hook in Thingforge"]),
        ("Spools", "circle.circle.fill", .teal, ["How much PLA have I got in Thingforge"]),
    ]

    var body: some View {
        SnippetCard {
            CardRows(spacing: Tokens.Spacing.m) {
                ForEach(shortcuts, id: \.title) { shortcut in
                    HStack(alignment: .top, spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: shortcut.symbol, color: shortcut.color)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(shortcut.title)).font(.headline)
                            ForEach(shortcut.phrases, id: \.self) { phrase in
                                Label(context.text("\u{201C}\(phrase)\u{201D}"), systemImage: "waveform")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
