// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where a camera comes from (forge `docs/camera-monitoring.md`): the source picker groups
/// cameras by it, and tiles name it.
public enum CameraSource: String, CaseIterable, Identifiable, Sendable {
    /// The printer's own camera, through its connector.
    case thisPrinter
    /// A camera in the person's Apple Home.
    case appleHome
    /// A camera found on the local network.
    case network
    /// A stream at an address the person typed.
    case address

    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .thisPrinter: LocalizedStringResource("This Printer", bundle: .module, comment: "Camera source: name")
        case .appleHome: LocalizedStringResource("Apple Home", bundle: .module, comment: "Camera source: name")
        case .network: LocalizedStringResource("On This Network", bundle: .module, comment: "Camera source: name")
        case .address: LocalizedStringResource("By Address", bundle: .module, comment: "Camera source: name")
        }
    }

    public var systemImage: String {
        switch self {
        case .thisPrinter: "printer.fill"
        case .appleHome: "house.fill"
        case .network: "network"
        case .address: "link"
        }
    }

    /// Whether the app can keep a picture from it (Snapshot, Share, a time-lapse). iOS draws
    /// Apple Home video in its own process, so the app can show it but never read it.
    public var keepsImages: Bool { self != .appleHome }

    /// The source's full-color tile color: a source is a thing with an identity (rule 36).
    public var color: Color {
        switch self {
        case .thisPrinter: .orange
        case .appleHome: .yellow
        case .network: .blue
        case .address: .gray
        }
    }
}

/// What a camera can show right now.
public enum CameraState: String, CaseIterable, Identifiable, Sendable {
    case connecting, live
    /// The camera gives stills, refreshed every few seconds, not video.
    case snapshots
    case offline
    /// The app may not use the camera's source (Local Network, Apple Home).
    case noPermission
    /// The camera is only reachable at home, and the person isn't.
    case awayFromHome

    public var id: String { rawValue }

    /// Whether there's a picture to show.
    public var showsPicture: Bool { self == .live || self == .snapshots }

    public var title: LocalizedStringResource {
        switch self {
        case .connecting: LocalizedStringResource("Connecting…", bundle: .module, comment: "Camera state: title")
        case .live: LocalizedStringResource("Live", bundle: .module, comment: "Camera state: title")
        case .snapshots: LocalizedStringResource("Snapshots only", bundle: .module, comment: "Camera state: title")
        case .offline: LocalizedStringResource("Camera offline", bundle: .module, comment: "Camera state: title")
        case .noPermission: LocalizedStringResource("No access", bundle: .module, comment: "Camera state: title")
        case .awayFromHome: LocalizedStringResource("Only at home", bundle: .module, comment: "Camera state: title")
        }
    }

    public var message: LocalizedStringResource {
        switch self {
        case .connecting: LocalizedStringResource("Reaching the camera.", bundle: .module, comment: "Camera state: message")
        case .live: LocalizedStringResource("Live video.", bundle: .module, comment: "Camera state: message")
        case .snapshots: LocalizedStringResource("This camera sends a still every few seconds.", bundle: .module, comment: "Camera state: message")
        case .offline: LocalizedStringResource("The camera isn't answering. Check that it's on and connected.", bundle: .module, comment: "Camera state: message")
        case .noPermission: LocalizedStringResource("Allow Thingforge to use this camera's source in Settings.", bundle: .module, comment: "Camera state: message")
        case .awayFromHome: LocalizedStringResource("This camera can't be reached away from home. Set up remote access to watch from anywhere.", bundle: .module, comment: "Camera state: message")
        }
    }

    public var systemImage: String {
        switch self {
        case .connecting: "antenna.radiowaves.left.and.right"
        case .live: "video.fill"
        case .snapshots: "camera.shutter.button"
        case .offline: "video.slash.fill"
        case .noPermission: "lock.fill"
        case .awayFromHome: "house.badge.exclamationmark.fill"
        }
    }

    /// The one thing to do about it, if there's one: Retry, Open Settings, Set Up Remote Access.
    public var actionTitle: LocalizedStringResource? {
        switch self {
        case .offline: LocalizedStringResource("Retry", bundle: .module, comment: "Camera state: the one action")
        case .noPermission: LocalizedStringResource("Open Settings", bundle: .module, comment: "Camera state: the one action")
        case .awayFromHome: LocalizedStringResource("Set Up Remote Access", bundle: .module, comment: "Camera state: the one action")
        case .connecting, .live, .snapshots: nil
        }
    }
}

/// The message over a camera that has no picture to show: iOS's `ContentUnavailableView` with its
/// state's symbol, title and line, and the one action that helps. Compact, for tiles, it's the
/// state's label alone. Always dark, as camera surfaces are.
public struct CameraStateMessage: View {
    private let state: CameraState
    private let compact: Bool
    private let action: (() -> Void)?

    public init(_ state: CameraState, compact: Bool = false, action: (() -> Void)? = nil) {
        self.state = state
        self.compact = compact
        self.action = action
    }

    public var body: some View {
        Group {
            if compact {
                Label { Text(state.title).textRole(.header) } icon: { icon }
                    .font(.subheadline.weight(.semibold))
                    .padding(Tokens.Spacing.s)
            } else {
                ContentUnavailableView {
                    Label { Text(state.title) } icon: { icon }
                } description: {
                    Text(state.message)
                } actions: {
                    if let action, let title = state.actionTitle {
                        Button(action: action) { Text(title) }
                            .buttonStyle(.glass)
                            .controlSize(.large)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var icon: some View {
        if state == .connecting {
            ProgressView()
        } else {
            Image(systemName: state.systemImage).symbolRenderingMode(.hierarchical)
        }
    }
}

/// A camera as a tile: its picture (live, or a still that refreshes), a Live mark or the still's
/// age, and its name and source on a scrim at the bottom, the camera's overlay treatment. A
/// camera without a picture shows its state over a dark, blurred frame. The tile is content, so
/// it's solid (rule 33); open it into the live view with a zoom transition.
public struct CameraTile<Feed: View>: View {
    private let name: Text
    private let source: CameraSource
    private let state: CameraState
    private let age: Text?
    private let feed: Feed

    /// - Parameters:
    ///   - age: how old the still is, for a camera that gives snapshots: "3 s ago".
    ///   - feed: the picture, such as a `PrintFeed`; it's drawn even without one, blurred, so the
    ///     tile keeps its look.
    public init(name: Text, source: CameraSource, state: CameraState, age: Text? = nil, @ViewBuilder feed: () -> Feed) {
        self.name = name
        self.source = source
        self.state = state
        self.age = age
        self.feed = feed()
    }

    public var body: some View {
        Color.black
            .aspectRatio(16 / 9, contentMode: .fit)
            .overlay {
                feed
                    .blur(radius: state.showsPicture ? 0 : Tokens.Spacing.l)
                    .overlay { if !state.showsPicture { Color.black.opacity(0.55) } }
                    .accessibilityHidden(!state.showsPicture)
            }
            .overlay { if !state.showsPicture { CameraStateMessage(state, compact: true) } }
            .overlay(alignment: .bottom) {
                MediaScrim(.bottom, strength: 0.7)
                    .frame(height: Tokens.Size.hitTarget * 1.6)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    name.textRole(.header).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Label { Text(source.name) } icon: { Image(systemName: source.systemImage) }
                        .textRole(.caption)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(Tokens.Spacing.m)
            }
            .overlay(alignment: .topLeading) {
                Group {
                    if state == .live {
                        LiveMark()
                    } else if state == .snapshots {
                        OverlayCapsule(age ?? Text(state.title), systemImage: "camera.shutter.button")
                    }
                }
                .padding(Tokens.Spacing.s)
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
            .accessibilityElement(children: .combine)
    }
}

public extension View {
    /// Pinch to zoom a picture (1× to `maxScale`), drag to look around while zoomed, and double-tap
    /// to go back to 1× or to 2.5×; `quarterTurns` rotates it and `flipped` mirrors it, as a camera
    /// mounted sideways or upside down needs. VoiceOver zooms with its own zoom gesture.
    func zoomableMedia(scale: Binding<Double>, offset: Binding<CGSize>, quarterTurns: Int = 0, flipped: Bool = false,
                       maxScale: Double = 5) -> some View {
        modifier(ZoomableMedia(scale: scale, offset: offset, quarterTurns: quarterTurns, flipped: flipped, maxScale: maxScale))
    }
}

private struct ZoomableMedia: ViewModifier {
    @Binding var scale: Double
    @Binding var offset: CGSize
    let quarterTurns: Int
    let flipped: Bool
    let maxScale: Double
    @State private var pinchStart: Double?
    @State private var panStart: CGSize?
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: flipped ? -1 : 1, y: 1)
            .rotationEffect(.degrees(Double(quarterTurns) * 90))
            .scaleEffect(scale)
            .offset(offset)
            .paced(.forge(), value: quarterTurns, moves: true)
            .paced(.forge(), value: flipped, moves: true)
            .contentShape(.rect)
            .gesture(MagnifyGesture()
                .onChanged { value in
                    let start = pinchStart ?? scale
                    pinchStart = start
                    scale = min(max(start * value.magnification, 1), maxScale)
                }
                .onEnded { _ in
                    pinchStart = nil
                    if scale <= 1.01 { withAnimation(motion.resolveMovement(.forge())) { offset = .zero } }
                })
            .simultaneousGesture(DragGesture(minimumDistance: Tokens.Spacing.s)
                .onChanged { value in
                    guard scale > 1.01 else { return }
                    let start = panStart ?? offset
                    panStart = start
                    offset = CGSize(width: start.width + value.translation.width, height: start.height + value.translation.height)
                }
                .onEnded { _ in panStart = nil })
            .onTapGesture(count: 2) {
                withAnimation(motion.resolveMovement(.forge())) {
                    if scale > 1.01 {
                        scale = 1
                        offset = .zero
                    } else {
                        scale = 2.5
                    }
                }
            }
            .accessibilityZoomAction { action in
                switch action.direction {
                case .zoomIn: scale = min(maxScale, scale * 1.5)
                case .zoomOut:
                    scale = max(1, scale / 1.5)
                    if scale <= 1.01 { offset = .zero }
                @unknown default: break
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: scale <= 1.01) { _, new in new }
    }
}

#Preview("Camera tiles") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220))]) {
            ForEach(CameraState.allCases) { state in
                CameraTile(name: Text(verbatim: "Ender 3 Pro"), source: .thisPrinter, state: state, age: Text(verbatim: "3 s ago")) {
                    PrintFeed(moment: 20)
                }
            }
        }
        .padding()
    }
}
