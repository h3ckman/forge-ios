// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension CaptureEntries {
    static let topBar = GalleryEntry(
        id: "kit.capture-top-bar", name: "Top Bar and Grid",
        summary: "The top of a capture screen: badges at the leading edge, the HUD's switches at the trailing edge, and the grid when it's on.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("badges", "Badges and Switches"), Variant("grid", "With the Grid")],
        controls: [.textLength, .captureFeed, .toggle("macro", "Macro", true)],
        rules: [48, 33, 42, 43],
        builtFrom: ["CaptureTopBar", "CaptureGrid", "CaptureBadge", "Toggle", "GlassToggleStyle", ".toggleStyle(.glass)", "CaptureMoreMenu",
                    "GlassEffectContainer", "@Environment(\\.dynamicTypeSize)"],
        usedIn: ["Create › Part", "Create › Scan"],
        whenToUse: "The top edge of any capture screen. Side by side at the usual text sizes; at the accessibility sizes the switches take the first row and the badges the full width under it, so neither squeezes the other.",
        whenNotToUse: "Not for the bottom controls (the tool tray) or instructions (coaching, centered under the bar).",
        motion: "Badges bounce in as they arrive; switches fill as they turn on. The grid fades in and out with its switch. With Reduce Motion each change is at once.",
        snippet: """
        CaptureTopBar {
            CaptureBadge(Text("LiDAR ±2 mm"), systemImage: "dot.radiowaves.forward")
        } controls: {
            Toggle(isOn: $torch) { Label("Torch", systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill") }
                .toggleStyle(.glass)
            CaptureMoreMenu(Text("More")) { Toggle("Grid", systemImage: "squareshape.split.3x3", isOn: $grid) }
        }
        if grid { CaptureGrid() }
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        TopBarStage(context: context)
    }
}

private struct TopBarStage: View {
    let context: EntryContext
    @State private var torch = false
    @State private var grid: Bool

    init(context: EntryContext) {
        self.context = context
        _grid = State(initialValue: context.variant == "grid")
    }

    var body: some View {
        CaptureStage(context: context, condition: .daylight) { _, _ in
            ZStack(alignment: .top) {
                if grid {
                    CaptureGrid()
                        .transition(.opacity)
                }
                CaptureTopBar {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                        CaptureBadge(Text(context.captureTolerance(2)), systemImage: "dot.radiowaves.forward")
                        if context.flag("macro") {
                            CaptureBadge(Text(context.text("Macro")), systemImage: "camera.macro", tone: .on)
                        }
                    }
                } controls: {
                    GlassEffectContainer(spacing: Tokens.Spacing.s) {
                        HStack(spacing: Tokens.Spacing.s) {
                            Toggle(isOn: $torch) {
                                Label(context.text("Torch"), systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill")
                            }
                            .toggleStyle(.glass)
                            CaptureMoreMenu(Text(context.text("More"))) {
                                Toggle(context.text("Grid"), systemImage: "squareshape.split.3x3", isOn: $grid)
                            }
                        }
                    }
                }
                .padding(Tokens.Spacing.m)
            }
            .paced(value: grid)
        }
        .accessibilityIdentifier(context.id("top-bar"))
    }
}
