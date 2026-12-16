// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The spotlight: a tinted scrim with a concentric hole around one target at a time, and a
// short explanation beside it.

extension KitEntries {
    static let spotlight = GalleryEntry(
        id: "kit.spotlight", name: "Spotlight",
        summary: "Dims the screen and lights one place at a time, with a line on what it is.",
        group: .feedbackAndTeaching, layer: .component, status: .draft,
        variants: [Variant("single", "Single Highlight"), Variant("tour", "Three-Step Tour"),
                   Variant("new-feature", "New Feature, Fades")],
        states: [.full],
        controls: [.textLength, .choice("scrim", "Scrim", ["Standard", "Tinted"]),
                   .count("seconds", "Fades after (seconds)", 2...10, initial: 4)],
        rules: [46, 27, 13, 33, 39, 43],
        builtFrom: [".spotlight(_:isPresented:nextTitle:doneTitle:scrim:fadesAfter:onEnd:)", ".spotlightTarget(_:)",
                    "SpotlightStep", ".transformAnchorPreference(key:value:transform:)", ".overlayPreferenceValue(_:_:)",
                    "FillStyle(eoFill: true)", ".glassEffect(_:in:)", "@AccessibilityFocusState", ".accessibilityAction(.escape)",
                    ".keyboardShortcut(.cancelAction)", ".paced"],
        usedIn: ["Not yet: the Printer tab after setup", "The plate after an update that moves its tools"],
        whenToUse: "Showing where things are on a screen that's new or just changed: a short tour of a few stops, once, or one stop that fades to point out a feature that just arrived. Apply it to the screen the targets are on.",
        whenNotToUse: "Teaching one control (a popover tip, rule 27), anything the screen should say itself, or while someone's in the middle of a task. Never two tours in a row, and never more than about five stops.",
        motion: "The scrim fades in; the hole slides and resizes from one target to the next, and the explanation cross-fades beside it. The new-feature stop fades out on its own, but stays while VoiceOver is on. With Reduce Motion everything changes at once.",
        snippet: """
        PrinterScreen()
            .spotlight([
                SpotlightStep(target: "status", title: Text("Status"), message: Text("What the printer's doing now.")),
                SpotlightStep(target: "temps", title: Text("Temperatures"), message: Text("Tap one to set a target.")),
            ], isPresented: $touring, nextTitle: Text("Next"), doneTitle: Text("Done"))

        // on each target:
        header.spotlightTarget("status")
        """,
        stage: .inline(minHeight: 460), backdrop: .grouped
    ) { context in
        SpotlightStage(context: context)
    }
}

private struct SpotlightStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.tintColor) private var tintColor
    @State private var presented = true
    @State private var ending: SpotlightEnding?
    @State private var paused = false

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            PrinterPanel(context: context, paused: $paused)
                .spotlight(steps, isPresented: $presented, nextTitle: Text(context.text("Next")),
                           doneTitle: Text(context.text("Done")), scrim: scrim, fadesAfter: fadesAfter) { ending = $0 }
                .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            HStack {
                if let ending {
                    Text(endingText(ending)).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Button(context.variant == "tour" ? "Start the Tour Again" : "Show Again", systemImage: "arrow.counterclockwise") {
                    ending = nil
                    presented = true
                }
                .actionButton(.secondary)
                .disabled(presented)
                .accessibilityIdentifier(context.id("again"))
            }
        }
        .frame(maxWidth: 480)
        .accessibilityIdentifier(context.id("stage"))
    }

    private var scrim: Color {
        context.choice("scrim") == "Tinted" ? tintColor.opacity(0.35) : Color(Tokens.Color.scrim)
    }

    /// Cards and snapshots hold the first stop still.
    private var fadesAfter: Double? {
        guard context.variant == "new-feature", !isThumbnail, !isSnapshot else { return nil }
        return Double(context.count("seconds"))
    }

    private var steps: [SpotlightStep] {
        switch context.variant {
        case "tour":
            [SpotlightStep(target: "status", title: Text(context.text("Status")),
                           message: Text(context.text("What the printer is doing, and how far along it is.",
                                                      long: "What the printer is doing right now, and how far along the print is.")),
                           systemImage: "printer.fill", targetCornerRadius: Tokens.Radius.l),
             SpotlightStep(target: "temperatures", title: Text(context.text("Temperatures")),
                           message: Text(context.text("Tap one to set a new target.")),
                           systemImage: "thermometer.medium", targetCornerRadius: Tokens.Radius.l),
             SpotlightStep(target: "controls", title: Text(context.text("Controls")),
                           message: Text(context.text("Pause or stop here. Stopping asks first.")),
                           systemImage: "pause.circle")]
        case "new-feature":
            [SpotlightStep(target: "camera", title: Text(context.text("New: Camera", long: "New: watch the print on the camera")),
                           message: Text(context.text("Watch the print from anywhere.")), systemImage: "sparkles")]
        default:
            [SpotlightStep(target: "temperatures", title: Text(context.text("Temperatures")),
                           message: Text(context.text("Tap one to set a new target.",
                                                      long: "Tap the nozzle or the bed to set a new target temperature.")),
                           systemImage: "thermometer.medium", targetCornerRadius: Tokens.Radius.l)]
        }
    }

    private func endingText(_ ending: SpotlightEnding) -> String {
        switch ending {
        case .finished: context.text("Finished")
        case .dismissed: context.text("Dismissed")
        case .faded: context.text("Faded")
        }
    }
}

/// A small printer screen to light: status, temperatures, controls and the camera.
private struct PrinterPanel: View {
    let context: EntryContext
    @Binding var paused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            HStack {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text("Ender 3 Pro", long: "Ender 3 Pro in the workshop")).font(.headline)
                    Text(context.text("tower.3mf · 72 min left")).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                PrinterStateBadge(paused ? .paused : .printing, detail: Text(0.42, format: .percent.precision(.fractionLength(0))))
            }
            .padding(Tokens.Spacing.m)
            .background(Backdrop.groupedBackground, in: .rect(cornerRadius: Tokens.Radius.l))
            .spotlightTarget("status")

            HStack(spacing: Tokens.Spacing.m) {
                temperature(context.text("Nozzle"), value: 215, target: 215, symbol: "flame.fill")
                temperature(context.text("Bed"), value: 60, target: 60, symbol: "square.fill")
            }
            .spotlightTarget("temperatures")

            HStack(spacing: Tokens.Spacing.m) {
                Button(paused ? "Resume" : "Pause", systemImage: paused ? "play.fill" : "pause.fill") { paused.toggle() }
                    .actionButton(.secondary)
                    .accessibilityIdentifier(context.id("pause"))
                Button("Stop", systemImage: "stop.fill", role: .destructive) {}
                    .actionButton(.secondary)
                Spacer()
                Button("Camera", systemImage: "video.fill") {}
                    .labelStyle(.iconOnly)
                    .actionButton(.secondary)
                    .spotlightTarget("camera")
                    .accessibilityIdentifier(context.id("camera"))
            }
            .spotlightTarget("controls")
        }
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface)
    }

    private func temperature(_ name: String, value: Int, target: Int, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Label(name, systemImage: symbol).font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: "\(value) °C").font(.title2.weight(.semibold).monospacedDigit())
            Text(context.text("Target \(target) °C")).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Tokens.Spacing.m)
        .background(Backdrop.groupedBackground, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}
