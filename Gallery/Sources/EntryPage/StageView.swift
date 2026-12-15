// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The stage: the live entry at real size over its backdrop, interactive. Compare splits it
/// into System beside Thingforge, or Light beside Dark; Replay draws it again, so it appears
/// the way it does in the app.
struct StageView: View {
    let entry: GalleryEntry
    let context: EntryContext
    @Binding var backdrop: BackdropKind
    let compare: EntryPage.Compare
    let replay: Int
    let capture: StageCapture

    @Environment(\.stageWidth) private var stageWidth
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            switch compare {
            case .off:
                stage
            case .theme:
                split(stage.tint(nil), Text("System"), stage.tint(Color(Tokens.Color.accent)), Text("Thingforge"))
            case .appearance:
                split(stage.environment(\.colorScheme, .light), Text("Light"),
                      stage.environment(\.colorScheme, .dark), Text("Dark"))
            }
        }
        .frame(maxWidth: stageWidth.width ?? .infinity)
        .frame(maxWidth: .infinity)
        .environment(\.horizontalSizeClass, narrowed ? .compact : sizeClass)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { capture.frame = $0 }
        .task(id: CaptureKey(variant: context.variant, state: context.state, values: context.values, compare: compare,
                             backdrop: backdrop, replay: replay)) {
            try? await Task.sleep(for: .milliseconds(700))
            capture.take()
        }
    }

    /// The stage is narrowed below the medium breakpoint, so the entry lays out as on a phone.
    private var narrowed: Bool {
        guard let width = stageWidth.width else { return false }
        return width < WorkspaceLayout.mediumMinWidth
    }

    private var stage: some View {
        ZStack {
            Backdrop(backdrop)
            entry.view(context)
                .padding(entry.stage.isScreen ? 0 : Tokens.Spacing.xl)
                .environment(\.presentsOnAppear, true)
                .id(replay)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
        }
        .frame(minHeight: minHeight, maxHeight: entry.stage.isScreen ? screenHeight : nil)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .overlay(alignment: .topTrailing) { backdropMenu }
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: replay)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(GalleryID.stage(entry.id))
    }

    private func split(_ first: some View, _ firstLabel: Text, _ second: some View, _ secondLabel: Text) -> some View {
        let layout = sizeClass == .regular && !entry.stage.isScreen
            ? AnyLayout(HStackLayout(spacing: Tokens.Spacing.m)) : AnyLayout(VStackLayout(spacing: Tokens.Spacing.m))
        return layout {
            VStack(spacing: Tokens.Spacing.xs) { first; firstLabel.font(.caption).foregroundStyle(.secondary) }
            VStack(spacing: Tokens.Spacing.xs) { second; secondLabel.font(.caption).foregroundStyle(.secondary) }
        }
    }

    private var minHeight: CGFloat {
        if case .inline(let height) = entry.stage { return height }
        return screenHeight
    }

    /// A phone's proportions for a whole-screen entry, no taller than the window allows.
    private var screenHeight: CGFloat { sizeClass == .regular ? 720 : 620 }

    private var backdropMenu: some View {
        Menu {
            Picker("Backdrop", selection: $backdrop) {
                ForEach(BackdropKind.allCases) { kind in
                    Label { Text(kind.name) } icon: { Image(systemName: kind.systemImage) }.tag(kind)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: backdrop.systemImage)
                .frame(width: Tokens.Size.hitTarget * 0.75, height: Tokens.Size.hitTarget * 0.75)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(Text("Backdrop"))
        .accessibilityIdentifier("stage.backdrop")
        .padding(Tokens.Spacing.s)
        .opacity(entry.stage.isScreen ? 0 : 1)
    }
}

private struct CaptureKey: Equatable {
    let variant: String
    let state: EntryState
    let values: ControlValues
    let compare: EntryPage.Compare
    let backdrop: BackdropKind
    let replay: Int
}

/// The stage as a picture, for Share. It's taken from the window a moment after the stage
/// changes, so it holds exactly what's on screen, UIKit-drawn controls included.
@Observable @MainActor final class StageCapture {
    @ObservationIgnored var frame: CGRect = .zero
    private(set) var image: UIImage?

    func take() {
        guard frame.width > 1, frame.height > 1,
              let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first
        else { return }
        let visible = frame.intersection(window.bounds)
        guard !visible.isEmpty else { return }
        let renderer = UIGraphicsImageRenderer(bounds: CGRect(origin: .zero, size: visible.size))
        image = renderer.image { _ in
            window.drawHierarchy(in: CGRect(origin: CGPoint(x: -visible.minX, y: -visible.minY), size: window.bounds.size),
                                 afterScreenUpdates: false)
        }
    }
}

extension BackdropKind {
    var name: LocalizedStringResource {
        switch self {
        case .plain: "Plain"
        case .grouped: "Grouped"
        case .photo: "Photo"
        case .darkPhoto: "Dark Photo"
        case .busyTexture: "Busy Texture"
        }
    }

    var systemImage: String {
        switch self {
        case .plain: "square"
        case .grouped: "square.grid.3x1.below.line.grid.1x2"
        case .photo: "photo"
        case .darkPhoto: "moon.stars"
        case .busyTexture: "square.stack.3d.down.forward"
        }
    }
}
