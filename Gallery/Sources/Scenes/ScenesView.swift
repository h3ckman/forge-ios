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
    @State private var running: RunningScene?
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
                            Button { running = RunningScene(entry: scene) } label: {
                                SceneCard(scene: scene)
                            }
                            .buttonStyle(.card)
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
        .fullScreenCover(item: $running) { running in
            SceneRunner(scene: running.entry, launchStep: running.step) { self.running = nil }
                .zoomTransition(from: running.id, in: zoom)
        }
        .onAppear {
            // Once per launch: the scene `-GalleryOpenScene` names runs at once.
            guard !Self.launchHandled else { return }
            Self.launchHandled = true
            let launch = GalleryLaunch.current
            guard let scene = launch.scene.flatMap(Registry.entry), scene.layer == .scene else { return }
            running = RunningScene(entry: scene, step: launch.sceneStep)
        }
    }

    @MainActor private static var launchHandled = false

    private var columns: [GridItem] {
        if sizeClass == .regular, !typeSize.isAccessibilitySize {
            return [GridItem(.adaptive(minimum: 360), spacing: Tokens.Spacing.xl, alignment: .top)]
        }
        return [GridItem(.flexible())]
    }
}

/// The scene running full screen, and the step it starts at (`-GallerySceneStep`).
private struct RunningScene: Identifiable {
    let entry: GalleryEntry
    var step: String?
    var id: String { entry.id }
}

/// A scene's editorial card, the label of a `.buttonStyle(.card)` button: the running scene's
/// picture, its name, one line, and a chip for each pattern it's built from.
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens the scene, running live."))
    }
}

/// A scene running full screen, filling the screen with its own navigation. The Gallery's
/// floating control sits over it in a corner, with Close and Tune, so the environment can
/// change while it runs.
struct SceneRunner: View {
    let scene: GalleryEntry
    /// Where a scene with steps starts, from `-GallerySceneStep`; nil starts at its first.
    var launchStep: String?
    let close: () -> Void
    @Environment(GallerySettings.self) private var settings
    @Environment(\.sampleLanguage) private var sample
    @Environment(\.sampleConditions) private var conditions
    @State private var showsTune = false

    var body: some View {
        scene.view(scene.context(variant: scene.defaultVariant, state: scene.defaultState, sample: sample,
                                 conditions: conditions))
            .environment(\.sceneLaunchStep, launchStep)
            .withoutGalleryAccessory()
            .environment(\.presentsOnAppear, false)
            .overlay {
                RunnerControlHost(name: scene.name, settings: settings, tuneIsOpen: showsTune,
                                  close: close, tune: { showsTune = true })
                    .accessibilitySortPriority(1)
            }
            .sheet(isPresented: $showsTune) {
                EnvironmentSheet()
            }
            // A hardware keyboard's Esc closes the scene. Behind the scene, so it never takes a touch.
            .background {
                Button("Close Scene", action: close)
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .accessibilityAction(.escape, close)
    }
}
