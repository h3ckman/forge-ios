// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FoundationsView {
    /// Regular, clear, tinted and interactive glass over each of the five backdrops, and glass
    /// shapes merging and splitting in a container. Glass is only for the control layer
    /// (rule 33); this page is where it's judged over real content.
    struct GlassPage: View {
        @Environment(GallerySettings.self) private var settings: GallerySettings?
        @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
        @Namespace private var shapes
        @State private var gap = Tokens.Spacing.xxl
        @State private var together = false
        @State private var united = false
        @State private var backdrop = BackdropKind.photo

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    if reduceTransparency {
                        Label("Reduce Transparency is on: iOS draws glass frosted and more opaque (rule 45).",
                              systemImage: "circle.lefthalf.filled")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Block(Text("Kinds of glass"), note: Text("Regular for bars and controls; clear over media; tinted for the one prominent control; interactive for glass you press.")) {
                        VStack(spacing: Tokens.Spacing.m) {
                            ForEach(BackdropKind.allCases) { kind in
                                panel(kind)
                            }
                        }
                    }
                    Block(Text("Merging"), note: Text("Glass shapes in one GlassEffectContainer melt together as they come close and split as they part.")) {
                        merging
                    }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .background(Backdrop.groupedBackground)
            .pageControls("Glass") {
                Picker("Backdrop", selection: $backdrop) {
                    ForEach(BackdropKind.allCases) { Text($0.name).tag($0) }
                }
                Toggle("Together", isOn: $together)
                Toggle("Unite the first two", isOn: $united)
                LabeledContent("Gap") {
                    Slider(value: $gap, in: 0...(Tokens.Spacing.xxxl * 1.5)) { Text("Gap") }
                        .disabled(together)
                }
            }
        }

        private var tint: Color { settings?.theme.tint ?? .blue }

        private func panel(_ kind: BackdropKind) -> some View {
            Backdrop(kind)
                .frame(minHeight: 150)
                .overlay {
                    FlowLayout(spacing: Tokens.Spacing.s, lineSpacing: Tokens.Spacing.s) {
                        sample("Regular", systemImage: "printer.fill", glass: .regular)
                        sample("Clear", systemImage: "photo", glass: .clear)
                        sample("Tinted", systemImage: "play.fill", glass: .regular.tint(tint))
                        Button {} label: {
                            Label("Interactive", systemImage: "hand.tap")
                                .padding(.horizontal, Tokens.Spacing.m)
                                .padding(.vertical, Tokens.Spacing.s)
                                .frame(minHeight: Tokens.Size.hitTarget)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .accessibilityIdentifier("foundations.glass.interactive.\(kind.rawValue)")
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(Tokens.Spacing.m)
                }
                .overlay(alignment: .topLeading) {
                    Text(kind.name)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, Tokens.Spacing.s)
                        .padding(.vertical, Tokens.Spacing.xxs)
                        .background(Backdrop.groupedSurface, in: .capsule)
                        .padding(Tokens.Spacing.s)
                }
                .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        }

        private func sample(_ name: LocalizedStringResource, systemImage: String, glass: Glass) -> some View {
            Label { Text(name) } icon: { Image(systemName: systemImage) }
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.s)
                .frame(minHeight: Tokens.Size.hitTarget)
                .glassEffect(glass, in: .capsule)
        }

        private var merging: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                Backdrop(backdrop)
                    .frame(height: 200)
                    .overlay {
                        GlassEffectContainer(spacing: Tokens.Spacing.xxl) {
                            HStack(spacing: together ? 0 : gap) {
                                ForEach(["printer.fill", "flame.fill", "fan.fill"], id: \.self) { name in
                                    Image(systemName: name)
                                        .font(.title2)
                                        .frame(width: Tokens.Size.hitTarget * 1.4, height: Tokens.Size.hitTarget * 1.4)
                                        .glassEffect(.regular.interactive(), in: .circle)
                                        .glassEffectID(name, in: shapes)
                                        .glassEffectUnion(id: united && name != "fan.fill" ? "pair" : nil, namespace: shapes)
                                }
                            }
                        }
                        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: together)
                        .paced(.forge(), value: united)
                    }
                    .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    LabeledContent {
                        Slider(value: $gap, in: 0...(Tokens.Spacing.xxxl * 1.5)) { Text("Gap") }
                            .frame(maxWidth: 260)
                            .disabled(together)
                            .accessibilityIdentifier("foundations.glass.gap")
                    } label: {
                        Text("Gap")
                    }
                    Toggle("Together", isOn: $together)
                        .accessibilityIdentifier("foundations.glass.together")
                    Toggle("Unite the first two", isOn: $united)
                        .accessibilityIdentifier("foundations.glass.union")
                    Picker("Backdrop", selection: $backdrop) {
                        ForEach(BackdropKind.allCases) { Text($0.name).tag($0) }
                    }
                    .accessibilityIdentifier("foundations.glass.backdrop")
                }
                .padding(Tokens.Spacing.l)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
            }
        }
    }
}
