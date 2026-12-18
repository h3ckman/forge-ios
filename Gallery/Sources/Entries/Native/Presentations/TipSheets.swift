// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension PresentationsEntries {
    static let tipSheets = GalleryEntry(
        id: "native.tip-sheets", name: "Tip sheets",
        summary: "A short sheet that introduces a feature or asks before a permission.",
        group: .presentations, layer: .native,
        variants: [Variant("feature", "New feature"), Variant("permission", "Before a permission"), Variant("help", "Help page")],
        states: [.full],
        controls: [.textLength],
        rules: [16, 23, 24, 26, 27],
        builtFrom: [".sheet(isPresented:)", ".presentationDetents([.height(_:)])", ".onGeometryChange(for:of:action:)",
                    "Label", "Button(role: .close)", ".buttonStyle(.glassProminent)", ".tint(.accentFill)", "ScrollView", ".safeAreaBar(edge: .bottom)"],
        usedIn: ["First use of the plate's Measure", "Finding printers on the network", "Supports help"],
        whenToUse: "Once, the first time a feature is in reach: what it does in two or three lines, and Continue. Before the system asks for a permission: why Thingforge needs it and what stays on the device (rule 26). A help page for one setting, at a medium detent.",
        whenNotToUse: "Not to teach one control (a tip, rule 27), not on every launch, and not for news or promotions. Never in front of a task someone is trying to finish.",
        motion: "Rises to exactly its content's height and settles; Continue lowers it. With Reduce Motion it fades.",
        snippet: """
        .sheet(isPresented: $introducesMeasure) {
            MeasureIntro()
                .presentationDetents([.height(contentHeight)])
        }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        TipSheetsStage(context: context)
    }
}

private struct TipSheetsStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var presented = false

    var body: some View {
        NavigationStack {
            PresentationsEntries.PlateCanvas(model: Samples.models[2])
                .navigationTitle(context.text(context.variant == "permission" ? "Printer" : "Plate"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            presented = true
                        } label: {
                            Label(context.text(triggerTitle), systemImage: triggerSymbol)
                        }
                        .accessibilityIdentifier(context.id("open"))
                    }
                }
        }
        .sheet(isPresented: $presented) {
            switch context.variant {
            case "help": HelpSheet(context: context)
            case "permission": IntroSheet(context: context, permission: true)
            default: IntroSheet(context: context, permission: false)
            }
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }

    private var triggerTitle: String {
        switch context.variant {
        case "help": "Help"
        case "permission": "Find Printers"
        default: "Measure"
        }
    }

    private var triggerSymbol: String {
        switch context.variant {
        case "help": "questionmark.circle"
        case "permission": "dot.radiowaves.left.and.right"
        default: "ruler"
        }
    }
}

/// Fitted to its content: a symbol, a title, a few lines, then the buttons stacked at the
/// bottom, Continue filled over a text Not Now (rules 23, 24). The words scroll under buttons
/// that stay pinned, so at the largest text sizes the sheet grows to full height and still
/// ends in its buttons.
private struct IntroSheet: View {
    let context: EntryContext
    let permission: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var contentHeight: CGFloat = 320
    @State private var buttonsHeight: CGFloat = 100

    /// The device it runs on, in the system's words: "iPhone", "iPad".
    private var device: String { UIDevice.current.localizedModel }

    var body: some View {
        ScrollView {
            VStack(spacing: Tokens.Spacing.xl) {
                VStack(spacing: Tokens.Spacing.m) {
                    Image(systemName: permission ? "dot.radiowaves.left.and.right" : "ruler")
                        .font(.largeTitle)
                        .imageScale(.large)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text(permission ? context.text("Find printers on your network") : context.text("Measure on the plate"))
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    if permission {
                        point("printer", context.text("Thingforge looks for Klipper and OctoPrint printers nearby, so you don't type addresses."))
                        point("lock.shield", context.text("It only looks on your local network. Nothing about your network leaves this \(device)."))
                        point("hand.raised", context.text("\(device) asks next. You can change this in Settings at any time."))
                    } else {
                        point("hand.tap", context.text("Tap two points on a model to see the distance between them."))
                        point("ruler", context.text("Distances are in millimeters, like your slicer's."))
                        point("arrow.uturn.backward", context.text("Tap Measure again to put the ruler away."))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding([.horizontal, .top], Tokens.Spacing.xl)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .stickyBar(.bottom, spacing: Tokens.Spacing.xl) {
            VStack(spacing: Tokens.Spacing.s) {
                // arrow.forward points the way reading goes, so it mirrors in right-to-left languages.
                PresentationsEntries.BottomButton(title: context.text("Continue"), systemImage: "arrow.forward",
                                                  id: context.id("continue")) {
                    dismiss()
                }
                Button(context.text("Not Now")) { dismiss() }
                    .controlSize(.large)
                    .accessibilityIdentifier(context.id("not-now"))
            }
            .padding([.horizontal, .bottom], Tokens.Spacing.xl)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { buttonsHeight = $0 }
        }
        .presentationDetents([.height(contentHeight + Tokens.Spacing.xl + buttonsHeight)])
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(.secondary)
        }
    }
}

/// A help page for one setting: large title, X trailing (rule 16), medium that pulls to large.
private struct HelpSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    Text(context.text("Supports hold up the parts of a model that hang over nothing, so they print in the air instead of drooping."))
                    Text(context.text("When to use them")).font(.headline)
                    Text(context.text("Turn them on when a part leans out more than about 45° or bridges a long gap. Tree supports touch the model in fewer places and snap off more cleanly."))
                    Text(context.text("After the print")).font(.headline)
                    Text(context.text("Bend the supports away from the model, then smooth the marks with a file or a sharp blade."))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Tokens.Spacing.l)
            }
            .navigationTitle(context.text("Supports"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
