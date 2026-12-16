// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Scenes: demo screens built only from kit pieces, with live sample data. Each is a big
/// editorial card, as in the App Store, with a picture of the running scene, its title, one
/// line and the patterns it uses; tapping one zooms it open full screen, where it runs live with
/// its own navigation, a Close button and Tune.
struct ScenesView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var running: GalleryEntry?
    @Namespace private var zoom

    private var scenes: [GalleryEntry] { Registry.all.filter { $0.layer == .scene } }

    var body: some View {
        NavigationStack {
            ScrollView {
                if scenes.isEmpty {
                    ContentUnavailableView("No Scenes Yet", systemImage: "theatermasks",
                                           description: Text("Scenes combine kit pieces into live Thingforge screens."))
                } else {
                    LazyVGrid(columns: columns, spacing: Tokens.Spacing.xl) {
                        ForEach(scenes) { scene in
                            Button { running = scene } label: {
                                SceneCard(scene: scene)
                            }
                            .buttonStyle(.plain)
                            .zoomSource(id: scene.id, in: zoom)
                            .accessibilityIdentifier(GalleryID.card(scene.id))
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.l)
                }
            }
            .background(Backdrop.groupedBackground)
            .navigationTitle("Scenes")
            .navigationSubtitle(Text("\(scenes.count) live screens"))
        }
        .fullScreenCover(item: $running) { scene in
            SceneRunner(scene: scene) { running = nil }
                .zoomTransition(from: scene.id, in: zoom)
        }
    }

    private var columns: [GridItem] {
        if sizeClass == .regular, !typeSize.isAccessibilitySize {
            return [GridItem(.adaptive(minimum: 360), spacing: Tokens.Spacing.xl, alignment: .top)]
        }
        return [GridItem(.flexible())]
    }
}

/// A scene's editorial card: the running scene's picture, its name, one line, and a chip for
/// each pattern it's built from.
private struct SceneCard: View {
    let scene: GalleryEntry
    @Environment(\.sampleLanguage) private var sample
    @Environment(\.sampleConditions) private var conditions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenPicture(entry: scene, context: scene.context(variant: scene.defaultVariant, state: scene.defaultState,
                                                               sample: sample, conditions: conditions),
                          size: CGSize(width: 393, height: 520), scale: 1.5)
                .frame(maxWidth: .infinity)
                .clipped()
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(scene.name).textRole(.title).font(.title2.bold())
                Text(scene.summary).textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                FlowLayout(spacing: Tokens.Spacing.xs, lineSpacing: Tokens.Spacing.xs) {
                    ForEach(scene.builtFrom.prefix(6), id: \.self) { part in
                        Text(verbatim: part).textRole(.caption).font(.caption)
                            .padding(.horizontal, Tokens.Spacing.s)
                            .padding(.vertical, Tokens.Spacing.xxs)
                            .background(.quaternary, in: .capsule)
                    }
                }
                .padding(.top, Tokens.Spacing.xs)
            }
            .padding(Tokens.Spacing.l)
        }
        .inSurface(padding: 0)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens the scene, running live."))
    }
}

/// A scene running full screen: its own navigation above a slim strip with Close and Tune, so
/// the environment can change while it runs. The strip sits under the scene rather than over
/// it, so it never covers a scene's tab bar, bottom bar or full-width buttons.
struct SceneRunner: View {
    let scene: GalleryEntry
    let close: () -> Void
    @Environment(GallerySettings.self) private var settings
    @Environment(\.sampleLanguage) private var sample
    @Environment(\.sampleConditions) private var conditions
    @State private var showsTune = false

    var body: some View {
        VStack(spacing: 0) {
            scene.view(scene.context(variant: scene.defaultVariant, state: scene.defaultState, sample: sample,
                                     conditions: conditions))
                .withoutGalleryAccessory()
                .environment(\.presentsOnAppear, false)
            strip
        }
        .sheet(isPresented: $showsTune) {
            EnvironmentSheet()
        }
        .accessibilityAction(.escape, close)
    }

    private var strip: some View {
        HStack(spacing: Tokens.Spacing.s) {
            GlassEffectContainer {
                HStack(spacing: Tokens.Spacing.s) {
                    Button("Close Scene", systemImage: "xmark", action: close)
                        .accessibilityIdentifier("scene.close")
                    Button(String(localized: EnvironmentSheet.title), systemImage: settings.isDevice ? "wrench.adjustable"
                                                                                              : EnvironmentSheet.systemImage) {
                        showsTune = true
                    }
                    .accessibilityIdentifier("scene.tune")
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
            }
            Text(scene.name)
                .textRole(.caption)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.vertical, Tokens.Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}
