// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ProjectFormat
import SwiftUI

/// Over Part's camera (docs/plans/create-camera.md, E2; round 3's 5.1): the object in focus
/// outlined, its box with corner dots and hidden edges dashed, and under it the size line,
/// "≈ 84 × 45 × 78 mm · LiDAR ±8", with *Use*. The scene mesh itself is drawn by the camera
/// (E1). Taps go through to the camera, except on *Use*.
struct ObjectInFocusLayer: View {
    let tracker: ObjectInFocusTracker
    /// Whether *Use* shows (not in full screen, where only the shutter stays).
    var showsUse = true
    let onUse: (ObjectSize) -> Void

    var body: some View {
        GeometryReader { geometry in
            if let object = tracker.object, let projection = tracker.projection,
               let drawing = object.drawing(with: projection, viewSize: geometry.size) {
                ZStack(alignment: .topLeading) {
                    ObjectInFocusShape(drawing: drawing)
                        .allowsHitTesting(false)
                    SizeLine(size: object.size, showsUse: showsUse) { onUse(object.size) }
                        .fixedSize()
                        .position(Self.labelPosition(drawing.labelAnchor, in: geometry.size))
                }
                .animation(.easeOut(duration: 0.15), value: object.size)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Just below the box, kept inside the view and clear of the controls at the bottom
    /// (the describe field, goals and capture bar; on a phone on its side they stand at the
    /// trailing edge, so less is kept).
    static func labelPosition(_ anchor: CGPoint, in size: CGSize) -> CGPoint {
        let bottom: CGFloat = size.height < 500 ? 60 : 200
        return CGPoint(x: min(max(anchor.x, 140), max(140, size.width - 140)),
                       y: min(max(anchor.y + 30, 60), max(60, size.height - bottom)))
    }
}

/// The outline, the box and its corners.
private struct ObjectInFocusShape: View {
    let drawing: ObjectInFocusDrawing

    var body: some View {
        Canvas { context, _ in
            var outline = Path()
            outline.addLines(drawing.outline)
            outline.closeSubpath()
            context.stroke(outline, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))

            var visible = Path(), hidden = Path()
            for edge in drawing.edges {
                if edge.hidden {
                    hidden.move(to: edge.from)
                    hidden.addLine(to: edge.to)
                } else {
                    visible.move(to: edge.from)
                    visible.addLine(to: edge.to)
                }
            }
            context.stroke(hidden, with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            context.stroke(visible, with: .color(.white), style: StrokeStyle(lineWidth: 1.5))
            for corner in drawing.corners {
                context.fill(Path(ellipseIn: CGRect(x: corner.x - 3, y: corner.y - 3, width: 6, height: 6)), with: .color(.white))
            }
        }
        .shadow(color: .black.opacity(0.4), radius: 1)
        .accessibilityHidden(true)
    }
}

/// "≈ 84 × 45 × 78 mm · LiDAR ±8" and *Use*.
private struct SizeLine: View {
    let size: ObjectSize
    let showsUse: Bool
    let onUse: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(ObjectSizeText.line(size))
                .font(.subheadline.monospacedDigit().weight(.medium))
                .foregroundStyle(.white)
                .accessibilityLabel(ObjectSizeText.spoken(size))
            if showsUse {
                Button("Use", action: onUse)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.glassProminent)
                    .accessibilityHint("Adds the width, depth and height as LiDAR readings")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, showsUse ? 4 : 12)
        .padding(.vertical, 4)
        .glassEffect(.regular, in: .capsule)
    }
}

/// How the object's size is written.
enum ObjectSizeText {
    static func number(_ mm: Double, locale: Locale) -> String {
        mm.formatted(.number.precision(.fractionLength(0)).locale(locale))
    }

    /// "≈ 84 × 45 × 78 mm · LiDAR ±8": width × depth × height.
    static func line(_ size: ObjectSize, locale: Locale = .current) -> String {
        let (w, d, h) = (number(size.widthMM, locale: locale), number(size.depthMM, locale: locale), number(size.heightMM, locale: locale))
        let tolerance = number(size.toleranceMM, locale: locale)
        return String(localized: "≈ \(w) × \(d) × \(h) mm · LiDAR ±\(tolerance)")
    }

    static func spoken(_ size: ObjectSize, locale: Locale = .current) -> String {
        let (w, d, h) = (number(size.widthMM, locale: locale), number(size.depthMM, locale: locale), number(size.heightMM, locale: locale))
        let tolerance = number(size.toleranceMM, locale: locale)
        return String(localized: "About \(w) millimeters wide, \(d) deep and \(h) high, LiDAR, plus or minus \(tolerance)")
    }
}

extension CaptureSession {
    /// *Use* on the object in focus: its width, depth and height as three LiDAR readings, each
    /// answering its prompt. Like every LiDAR reading they rank below anything measured by hand,
    /// and one too uncertain to use is marked so.
    func use(_ size: ObjectSize, taken: Date = .now) {
        for (dimension, prompt) in [(ObjectSize.Dimension.width, DimensionPrompt.width), (.depth, .depth), (.height, .height)] {
            add(DimensionReading(valueMM: size.value(dimension), source: .lidar, toleranceMM: size.toleranceMM, taken: taken),
                label: prompt.label, prompt: prompt)
        }
    }
}
