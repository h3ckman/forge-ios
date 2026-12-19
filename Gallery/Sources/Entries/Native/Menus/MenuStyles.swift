// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension MenusAndPickersEntries {
    static let menuStyles = GalleryEntry(
        id: "native.menu-styles", name: "Menu button styles",
        summary: "The button a menu opens from: its weight, its indicator, its order.",
        group: .menusAndPickers, layer: .native,
        variants: [
            Variant("styles", "Button styles"),
            Variant("primary", "With a primary action"),
            Variant("indicator", "Indicator"),
            Variant("order", "Order"),
            Variant("sizes", "Sizes"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .choice("label", "Label", ["Title and icon", "Icon only", "Title only"])],
        rules: [19, 23, 33, 43],
        builtFrom: ["Menu", ".menuStyle(.button)", ".buttonStyle(.borderless)", ".buttonStyle(.bordered)",
                    ".buttonStyle(.borderedProminent)", ".buttonStyle(.glass)", ".buttonStyle(.glassProminent)", ".tint(.accentFill)",
                    "Menu(content:label:primaryAction:)", ".menuIndicator(_:)", ".menuOrder(.fixed)",
                    ".menuOrder(.priority)", ".controlSize(_:)"],
        usedIn: ["Plate (Print)", "Projects (Add)", "Model detail (Export)", "Printer (More)"],
        whenToUse: """
            Weigh a menu's button like any button (rule 23): borderless in rows and text, bordered beside \
            other actions, prominent for the page's main choice, glass over the canvas and photos. A primary \
            action runs the usual command on a tap and opens the alternatives on touch and hold. Show the \
            indicator when the button doesn't look like it opens anything; keep the written order with \
            .fixed when the order means something, and let .priority put the first item nearest the finger \
            when the menu opens upward.
            """,
        whenNotToUse: """
            Two prominent menus side by side, glass on a plain page, or a primary-action menu whose tap and \
            hold do unrelated things.
            """,
        motion: """
            Each style presses like its button, then the menu grows out of it and shrinks back on a choice; \
            the glass styles morph their glass into the menu. With Reduce Motion the menu fades.
            """,
        snippet: """
            Menu("Export", systemImage: "square.and.arrow.up") {
                Button("3MF") { … }
                Button("STL") { … }
            }
            .menuStyle(.button)
            .buttonStyle(.bordered)
            .menuIndicator(.visible)
            .menuOrder(.fixed)
            """,
        stage: .inline(minHeight: 300)
    ) { context in
        MenuStylesStage(context: context)
    }
}

private struct MenuStylesStage: View {
    enum Weight: String, CaseIterable, Identifiable {
        case borderless, bordered, prominent = "bordered-prominent", glass, glassProminent = "glass-prominent"
        var id: String { rawValue }
        var name: String {
            switch self {
            case .borderless: ".borderless"
            case .bordered: ".bordered"
            case .prominent: ".borderedProminent"
            case .glass: ".glass"
            case .glassProminent: ".glassProminent"
            }
        }
    }

    let context: EntryContext
    @State private var last: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            switch context.variant {
            case "primary": primaryRows
            case "indicator": indicatorRows
            case "order": orderRows
            case "sizes": sizeRows
            default: styleRows
            }
            Text(last.map { context.text("Chose \($0)") } ?? hint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
        }
        .padding(Tokens.Spacing.l)
        .background(.background, in: .rect(cornerRadius: Tokens.Radius.l))
        .frame(maxWidth: 480)
        .disabled(context.state == .disabled)
    }

    private var hint: String {
        switch context.variant {
        case "primary": context.text("Tap to run the usual command; touch and hold for the rest.")
        case "indicator": context.text("The indicator says a menu is behind the button.")
        case "order": context.text("Open both: .fixed keeps the order as written; .priority puts the first item nearest your finger.")
        case "sizes": context.text("The same menu at each control size.")
        default: context.text("One menu in each of the system's button styles.")
        }
    }

    // MARK: The label every menu here uses

    @ViewBuilder private func label(_ title: String, systemImage: String) -> some View {
        switch context.choice("label") {
        case "Icon only": Label(title, systemImage: systemImage).labelStyle(.iconOnly)
        case "Title only": Text(title)
        default: Label(title, systemImage: systemImage)
        }
    }

    @ViewBuilder private var exportItems: some View {
        Button(context.text("3MF Project"), systemImage: "shippingbox") { last = context.text("3MF Project") }
        Button(context.text("STL Mesh"), systemImage: "cube") { last = context.text("STL Mesh") }
        Button(context.text("G-code"), systemImage: "doc.text") { last = context.text("G-code") }
        Button {} label: {
            Label {
                Text(context.text("STEP"))
                Text(context.text("Only for models made in Design"))
            } icon: {
                Image(systemName: "cube.transparent")
            }
        }
        .disabled(true)
    }

    // MARK: Button styles

    private var styleRows: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            styleGroup([.borderless, .bordered, .prominent])
            // Glass is for the layer over content (rule 33), so its rows sit on a photo, their
            // captions on a material so they read over it. The photo keeps a photo's proportions,
            // cropped to the rows, rather than stretching to their wide, short shape.
            styleGroup([.glass, .glassProminent], onPhoto: true)
                .padding(Tokens.Spacing.m)
                .background {
                    Color.clear
                        .overlay { Backdrop(.photo).aspectRatio(4 / 3, contentMode: .fill) }
                        .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                        .accessibilityHidden(true)
                }
                .environment(\.colorScheme, .dark)
        }
    }

    private func styleGroup(_ weights: [Weight], onPhoto: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            ForEach(weights) { weight in
                row(weight.name, onPhoto: onPhoto) {
                    styled(weight) {
                        Menu {
                            exportItems
                        } label: {
                            label(context.text("Export"), systemImage: "square.and.arrow.up")
                        }
                        .menuStyle(.button)
                    }
                    .accessibilityIdentifier(context.id("style-\(weight.id)"))
                }
            }
        }
    }

    @ViewBuilder private func styled(_ weight: Weight, @ViewBuilder _ menu: () -> some View) -> some View {
        switch weight {
        case .borderless: menu().buttonStyle(.borderless)
        case .bordered: menu().buttonStyle(.bordered)
        case .prominent: menu().buttonStyle(.borderedProminent).tint(.accentFill)
        case .glass: menu().buttonStyle(.glass)
        case .glassProminent: menu().buttonStyle(.glassProminent).tint(.accentFill)
        }
    }

    // MARK: Primary action

    private var primaryRows: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            Menu {
                Button(context.text("Import a File"), systemImage: "doc.badge.plus") { last = context.text("Import a File") }
                Button(context.text("Scan an Object"), systemImage: "cube.transparent") { last = context.text("Scan an Object") }
                Button(context.text("From Discover"), systemImage: "safari") { last = context.text("From Discover") }
            } label: {
                label(context.text("New Model"), systemImage: "plus")
            } primaryAction: {
                last = context.text("New Model")
            }
            .buttonStyle(.borderedProminent).tint(.accentFill)
            .accessibilityIdentifier(context.id("new"))
            Menu {
                ForEach(Samples.printers.dropFirst().prefix(3)) { printer in
                    Button(context.text("Print on \(printer.name)"), systemImage: printer.systemImage) {
                        last = context.text("Print on \(printer.name)")
                    }
                    .disabled(printer.state == .offline)
                }
            } label: {
                label(context.text("Print on Ender 3 Pro"), systemImage: "printer.fill")
            } primaryAction: {
                last = context.text("Print on Ender 3 Pro")
            }
            .buttonStyle(.glassProminent).tint(.accentFill)
            .accessibilityIdentifier(context.id("print"))
            Menu {
                exportItems
            } label: {
                label(context.text("Export 3MF"), systemImage: "square.and.arrow.up")
            } primaryAction: {
                last = context.text("3MF Project")
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier(context.id("export"))
        }
    }

    // MARK: Indicator

    private var indicatorRows: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            row(".menuIndicator(.visible)") {
                Menu { exportItems } label: { label(context.text("Export"), systemImage: "square.and.arrow.up") }
                    .menuIndicator(.visible)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("indicator-visible"))
            }
            row(".menuIndicator(.hidden)") {
                Menu { exportItems } label: { label(context.text("Export"), systemImage: "square.and.arrow.up") }
                    .menuIndicator(.hidden)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("indicator-hidden"))
            }
            row(".menuIndicator(.automatic)") {
                Menu { exportItems } label: { label(context.text("Export"), systemImage: "square.and.arrow.up") }
                    .buttonStyle(.bordered)
            }
        }
    }

    // MARK: Order

    private var orderRows: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            row(".menuOrder(.fixed)") {
                Menu { stepItems } label: { label(context.text("Steps"), systemImage: "list.number") }
                    .menuOrder(.fixed)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("order-fixed"))
            }
            row(".menuOrder(.priority)") {
                Menu { stepItems } label: { label(context.text("Steps"), systemImage: "list.number") }
                    .menuOrder(.priority)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("order-priority"))
            }
        }
    }

    @ViewBuilder private var stepItems: some View {
        Button(context.text("1. Home"), systemImage: "house") { last = context.text("Home") }
        Button(context.text("2. Heat"), systemImage: "flame") { last = context.text("Heat") }
        Button(context.text("3. Level the Bed"), systemImage: "level") { last = context.text("Level the Bed") }
        Button(context.text("4. Print"), systemImage: "printer") { last = context.text("Print") }
    }

    // MARK: Sizes

    private var sizeRows: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            ForEach([(ControlSize.mini, "Mini"), (.small, "Small"), (.regular, "Regular"), (.large, "Large"),
                     (.extraLarge, "Extra Large")], id: \.1) { size, name in
                row(name) {
                    Menu { exportItems } label: { label(context.text("Export"), systemImage: "square.and.arrow.up") }
                        .buttonStyle(.bordered)
                        .controlSize(size)
                }
            }
        }
    }

    /// A code caption beside its menu, or above it when the two don't fit side by side. Code
    /// never breaks inside an identifier: past the screen's width it shrinks instead.
    private func row(_ caption: String, onPhoto: Bool = false, @ViewBuilder _ menu: () -> some View) -> some View {
        let control = menu()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.m) {
                CodeCaption(text: caption, onPhoto: onPhoto)
                    .frame(maxWidth: .infinity, alignment: .leading)
                control.fixedSize()
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                CodeCaption(text: caption, onPhoto: onPhoto)
                control
            }
        }
    }
}

/// A style's name in code, on one line. Over a photo it sits on a material, as words over a
/// picture do (rule 33).
private struct CodeCaption: View {
    let text: String
    let onPhoto: Bool

    var body: some View {
        // Full size at every text size, breaking only before a dot, so an identifier stays whole.
        Text(verbatim: text.replacingOccurrences(of: ".", with: "\u{200B}."))
            .font(.footnote.monospaced())
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, onPhoto ? Tokens.Spacing.xs : 0)
            .padding(.vertical, onPhoto ? Tokens.Spacing.xxs : 0)
            .background(onPhoto ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(.clear),
                        in: .rect(cornerRadius: Tokens.Radius.s))
    }
}
