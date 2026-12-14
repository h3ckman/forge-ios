// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import SwiftUI
import UIKit

// The pieces of the camera page: what shows without a camera, the reticle, the shutter,
// the side buttons and the one hint.

/// Shown where the camera would be: in the Simulator, on a device without a camera, when
/// camera access is off, and while the camera starts (behind the permission alert, and
/// under the preview until it fades in). Describing, typing measurements, and importing
/// still work.
struct CameraPlaceholder: View {
    enum Reason { case noCamera, denied, starting }
    let reason: Reason
    /// A phone on its side: just the title.
    var isCompactHeight = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.16), Color(white: 0.06)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if reason == .starting {
                // Only the camera's place, nothing to read: it's gone in a moment.
                Color.clear
                    .accessibilityElement()
                    .accessibilityLabel("Starting the camera")
            } else {
                message
            }
        }
    }

    private var message: some View {
        VStack(spacing: 10) {
            if !isCompactHeight {
                Image(systemName: reason == .denied ? "video.slash" : "camera")
                    .font(.system(size: 40, weight: .light))
                    .accessibilityHidden(true)
            }
            Text(reason == .denied ? "Camera access is off" : "No camera here")
                .font(.headline)
            if !isCompactHeight {
                Text(reason == .denied
                     ? "Turn on camera access in Settings to photograph and measure. You can still describe the part or type its measurements."
                     : "Describe the part or type its measurements. Photos, measuring, and Object Capture use the camera on iPhone and iPad.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
            }
            if reason == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Open Settings", destination: url)
                    .buttonStyle(.glass)
            }
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding()
        .padding(.top, isCompactHeight ? 140 : 0)
        .padding(.bottom, isCompactHeight ? 0 : 160)
        .accessibilityElement(children: .combine)
    }
}

/// The crosshair in the middle of the view while measuring, as in Apple's Measure.
struct Reticle: View {
    var body: some View {
        ZStack {
            Circle().stroke(.white, lineWidth: 2).frame(width: 28, height: 28)
            Circle().fill(.white).frame(width: 4, height: 4)
        }
        .shadow(radius: 2)
        .accessibilityHidden(true)
    }
}

/// The shutter: a photo, or **+** while measuring. The page's only primary control.
struct ShutterButton: View {
    let isMeasuring: Bool
    var size: CGFloat = 72
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(.white, lineWidth: 4).frame(width: size, height: size)
                if isMeasuring {
                    Image(systemName: "plus").font(.title.weight(.semibold)).foregroundStyle(.white)
                } else {
                    Circle().fill(.white).frame(width: size - 14, height: size - 14)
                }
            }
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isMeasuring ? "Add measuring point" : "Take photo")
    }
}

/// A tool beside the shutter: a round glass button with its name under it.
struct SideButtonLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isOn = false
    /// Off in the narrow column of a phone on its side; the button keeps its name for
    /// VoiceOver.
    var showsTitle = true
    var thumbnail: URL?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let thumbnail {
                    LastPhoto(url: thumbnail)
                } else {
                    Image(systemName: systemImage)
                        // A fixed size, as the Camera app's controls: the circle doesn't grow.
                        .font(.system(size: 20))
                        .frame(width: 44, height: 44)
                        .background(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), in: .circle)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
            }
            // Five names don't fit across a phone at the larger text sizes: the icons stay, and a
            // long press shows the name in the large content viewer.
            if showsTitle && !dynamicTypeSize.isAccessibilitySize {
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    // Four tools and the shutter share a 375-point phone.
                    .minimumScaleFactor(0.8)
                    .shadow(color: .black.opacity(0.5), radius: 2)
            }
        }
        .foregroundStyle(.white)
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityShowsLargeContentViewer {
            Label(title, systemImage: systemImage)
        }
    }
}

/// The last photo taken, as the Photos tool's face.
private struct LastPhoto: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(.white.opacity(0.2))
            .frame(width: 44, height: 44)
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
            }
            .clipShape(.rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white, lineWidth: 1.5))
            .task(id: url) {
                let url = self.url
                image = await Task.detached { UIImage(contentsOfFile: url.path)?.preparingThumbnail(of: CGSize(width: 120, height: 120)) }.value
            }
    }
}

/// One thing to say at a time, under the top row: what to do while measuring, else the most
/// important hint, else the next step (`coaching`). The LiDAR distance shows only inside a hint
/// about distance ("Move closer · 62 cm").
struct HintPill: View {
    let conditions: CaptureConditions
    let backend: LiveCamera.Backend?
    let measuring: LocalizedStringKey?
    var coaching: LocalizedStringKey?

    var body: some View {
        if let measuring {
            Pill(text: Text(measuring), systemImage: "ruler")
        } else if let pressure = conditions.pressure.hint {
            Pill(text: Self.text(for: pressure), systemImage: Self.symbol(for: pressure))
        } else if let hint = conditions.hints.first {
            Pill(text: Self.text(for: hint, distance: backend == .lidar ? conditions.centerDistance : nil),
                 systemImage: Self.symbol(for: hint))
        } else if let coaching {
            Pill(text: Text(coaching), systemImage: "lightbulb", tint: nil)
        }
    }

    /// The phone slowing the camera down comes before every other hint (create-camera plan, E8).
    static func text(for hint: CameraPressure.Hint) -> Text {
        switch hint {
        case .phoneWarm: Text("Phone is warm: depth may be less accurate")
        case .batteryStrained: Text("Battery is low: the camera may slow down")
        }
    }

    static func symbol(for hint: CameraPressure.Hint) -> String {
        switch hint {
        case .phoneWarm: "thermometer.sun"
        case .batteryStrained: "battery.25percent"
        }
    }

    static func text(for hint: CaptureHint, distance: Float?) -> Text {
        let centimeters = distance.map { Int(($0 * 100).rounded()) }
        switch hint {
        case .moreLight: return Text("More light")
        case .moveCloser:
            return centimeters.map { Text("Move closer · \($0) cm") } ?? Text("Move closer")
        case .moveBack:
            return centimeters.map { Text("Move back · \($0) cm") } ?? Text("Move back")
        case .holdSteady: return Text("Hold steady")
        case .moreAngles(let missing): return Text("\(missing) more sides")
        }
    }

    static func symbol(for hint: CaptureHint) -> String {
        switch hint {
        case .moreLight: "lightbulb.max"
        case .moveCloser: "arrow.down.right.and.arrow.up.left"
        case .moveBack: "arrow.up.left.and.arrow.down.right"
        case .holdSteady: "hand.raised"
        case .moreAngles: "rotate.3d"
        }
    }
}

/// A small glass capsule over the camera.
struct Pill: View {
    let text: Text
    let systemImage: String
    /// Yellow for what the camera needs, green for what just happened, none for the next step.
    var tint: Color? = .yellow

    var body: some View {
        Label { text } icon: { Image(systemName: systemImage) }
            .font(.footnote.weight(.semibold))
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(.white)
            .glassEffect(tint.map { .regular.tint($0.opacity(0.35)) } ?? .regular, in: .capsule)
    }
}

/// A glass button over the camera's top row: *Type*, *Save*, *Undo*, *Done*.
struct CameraTopButton: View {
    let title: LocalizedStringKey
    var systemImage: String?
    var prominent = false
    let action: () -> Void

    var body: some View {
        if prominent {
            Button(action: action) { label }.buttonStyle(.glassProminent).fixedSize()
        } else {
            Button(action: action) { label }.buttonStyle(.glass).fixedSize()
        }
    }

    private var label: some View {
        Group {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 6)
        .frame(minHeight: 32)
    }
}
