// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlassAndOverlaysEntries {
    static let glassStates = GalleryEntry(
        id: "native.glass-states", name: "Glass in states",
        summary: "Glass buttons and shapes normal, selected, disabled and pressed, in Light and Dark.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("matrix", "Every state"), Variant("appearance", "Light and Dark"), Variant("texture", "Over busy texture")],
        states: [.full, .disabled],
        controls: [.textLength, .choice("behind", "Behind", ["Photo", "Dark photo", "Busy texture"]),
                   .toggle("labels", "Name the states", true)],
        rules: [1, 30, 33, 41, 42, 43, 45],
        builtFrom: [".buttonStyle(.glass)", ".buttonStyle(.glassProminent)", "Toggle(isOn:).toggleStyle(.button)",
                    ".glassEffect(.regular.interactive(), in: .capsule)", "Glass.tint(_:)", ".disabled(_:)",
                    ".environment(\\.colorScheme, _:)"],
        usedIn: ["Plate", "Capture", "Live printer", "G-code view"],
        whenToUse: "Checking that a floating control still reads in each of its states over what it really floats on. Selected is the prominent style or a toggle that's on; disabled dims and stops the flex; pressed is the flex under the finger. Check Light and Dark, and over the busiest content.",
        whenNotToUse: "Not a way to show state with tint alone: a selected tool also changes its symbol or label (rule 42). Don't fake a pressed look in a still: touch and hold to see it.",
        motion: "Interactive glass squashes and brightens while pressed and springs back on release; a toggle chip fills as it turns on. Disabled glass doesn't react. With Reduce Motion the flex is toned down by the system.",
        snippet: """
        Toggle(isOn: $showsSeams) {
            Label("Seams", systemImage: "smallcircle.filled.circle")
        }
        .toggleStyle(.button)
        .buttonStyle(.glass)

        Button("Slice") { slice() }
            .buttonStyle(.glassProminent)
            .disabled(plate.isEmpty)
        """,
        stage: .inline(minHeight: 420), backdrop: .grouped
    ) { context in
        GlassStatesStage(context: context)
    }
}

private enum GlassRowState: String, CaseIterable, Identifiable {
    case normal = "Normal", selected = "Selected", disabled = "Disabled", pressed = "Pressed"
    var id: String { rawValue }
}

private extension EntryContext {
    var statesBackdrop: BackdropKind {
        if variant == "texture" { return .busyTexture }
        switch choice("behind") {
        case "Dark photo": return .darkPhoto
        case "Busy texture": return .busyTexture
        default: return .photo
        }
    }
}

private struct GlassStatesStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            if context.variant == "appearance" {
                HStack(spacing: Tokens.Spacing.s) {
                    GlassStatesPanel(context: context, compact: true)
                        .environment(\.colorScheme, .light)
                    GlassStatesPanel(context: context, compact: true)
                        .environment(\.colorScheme, .dark)
                }
            } else {
                GlassStatesPanel(context: context, compact: false)
            }
        }
        .frame(maxWidth: Tokens.Spacing.xxxl * 10)
        .disabled(context.state == .disabled)
    }
}

/// One row per state over the backdrop: a glass button, a prominent one, an icon in a circle
/// and a custom glass capsule. Pressed is live: touch and hold to see the flex.
private struct GlassStatesPanel: View {
    let context: EntryContext
    let compact: Bool
    @Environment(\.colorScheme) private var scheme
    @State private var on = true

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if compact {
                Text(scheme == .dark ? "Dark" : "Light")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xxs)
                    .glassEffect(.regular, in: .capsule)
            }
            ForEach(GlassRowState.allCases) { state in
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    if context.flag("labels") {
                        Text(context.text(state == .pressed ? "Pressed: touch and hold" : state.rawValue))
                            .font(.caption.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Tokens.Spacing.s)
                            .padding(.vertical, Tokens.Spacing.xxs)
                            .background(.thinMaterial, in: .capsule)
                    }
                    row(state)
                        .disabled(state == .disabled)
                        .accessibilityIdentifier(context.id("\(compact ? (scheme == .dark ? "dark" : "light") : "row")-\(state.rawValue.lowercased())"))
                }
            }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { Backdrop(context.statesBackdrop) }
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
    }

    /// The row at its size, then at the regular size, then on two lines where even that doesn't
    /// fit (a phone's width), rather than labels broken a letter to a line or cut short.
    private func row(_ state: GlassRowState) -> some View {
        ViewThatFits(in: .horizontal) {
            buttons(state, wraps: false).controlSize(compact ? .regular : .large)
            buttons(state, wraps: false).controlSize(.regular)
            buttons(state, wraps: true).controlSize(.regular)
        }
    }

    private func buttons(_ state: GlassRowState, wraps: Bool) -> some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            let layout = wraps
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                : AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
            layout {
                HStack(spacing: Tokens.Spacing.s) { actions(state) }
                HStack(spacing: Tokens.Spacing.s) { pieces(state) }
            }
            .lineLimit(1)
        }
    }

    @ViewBuilder private func actions(_ state: GlassRowState) -> some View {
        let selected = state == .selected
        if selected {
            Toggle(isOn: $on) { Label(context.text("Seams"), systemImage: on ? "eye.fill" : "eye.slash") }
                .toggleStyle(.button)
                .buttonStyle(.glass)
        } else {
            Button(context.text("Preview"), systemImage: "eye") {}
                .buttonStyle(.glass)
        }
        if !compact {
            Button(context.text(selected ? "Sliced" : "Slice"), systemImage: selected ? "checkmark" : "square.stack.3d.up.fill") {}
                .buttonStyle(.glassProminent)
        }
    }

    @ViewBuilder private func pieces(_ state: GlassRowState) -> some View {
        let selected = state == .selected
        Group {
            if selected {
                Button(context.text("Move, selected"), systemImage: "arrow.up.and.down.and.arrow.left.and.right") {}
                    .buttonStyle(.glassProminent)
            } else {
                Button(context.text("Move"), systemImage: "arrow.up.and.down.and.arrow.left.and.right") {}
                    .buttonStyle(.glass)
            }
        }
        .labelStyle(.iconOnly)
        .buttonBorderShape(.circle)
        if !compact {
            GlassStatusPiece(context: context, selected: selected, disabled: state == .disabled)
        }
    }
}

/// A custom glass capsule in the same states: interactive glass when it can be pressed, plain
/// glass when it can't, and tinted (with a symbol change, rule 42) when selected.
private struct GlassStatusPiece: View {
    let context: EntryContext
    let selected: Bool
    let disabled: Bool
    @Environment(\.tintColor) private var tintColor

    private var glass: Glass {
        let base: Glass = selected ? .regular.tint(tintColor) : .regular
        return disabled ? base : base.interactive()
    }

    var body: some View {
        Button {} label: {
            Label(context.text(selected ? "Printing" : "Idle"), systemImage: selected ? "printer.fill" : "printer")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, Tokens.Spacing.m)
                .frame(minHeight: Tokens.Size.hitTarget)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(glass, in: .capsule)
        .opacity(disabled ? 0.5 : 1)
    }
}
