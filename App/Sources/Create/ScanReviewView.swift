// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import SwiftUI

/// The review's two parts: what was captured (the stage: Object Capture's point cloud, or the
/// cameras placed around the object) and the checklist. On a phone the checklist is a card
/// under the stage; on a wide window or a phone on its side it's a column on the right
/// (forge D-25, mockups round 3 Flow 6).
struct ScanReviewLayout<Stage: View, Panel: View>: View {
    @ViewBuilder var stage: Stage
    @ViewBuilder var panel: Panel

    @State private var panelHeight: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let layout = WorkspaceLayout(width: proxy.size.width)
            if layout == .expanded || layout == .large || WorkspaceLayout.isCompactHeight(proxy.size.height) {
                HStack(spacing: 0) {
                    stageArea
                    ScrollView {
                        panel.padding(20)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(width: layout == .large ? 400 : 360)
                    .background(.background.secondary)
                }
            } else {
                VStack(spacing: 0) {
                    stageArea
                    // The card keeps its own height up to two thirds of the screen, then scrolls
                    // (large text sizes).
                    ScrollView {
                        panel
                            .padding(20)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(panelHeight, proxy.size.height * 2 / 3))
                    .background(.background.secondary, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
                }
            }
        }
    }

    private var stageArea: some View {
        stage
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .environment(\.colorScheme, .dark)
    }
}

/// The checklist: the coverage ring, the thin side and what to do about it, the LiDAR size,
/// and the three actions.
struct ScanReviewPanel: View {
    let review: ScanReview
    var isCheckingCoverage = false
    /// Advice under the actions: too few photos, a device limit, photos that didn't match.
    var notes: [String] = []
    var footer: LocalizedStringKey?
    var primaryTitle: LocalizedStringKey = "Make a Model"
    var primaryDisabled = false
    let onMakeModel: () -> Void
    var onNext: ((ScanReview.Next) -> Void)?
    var onAddPhotos: ((ScanReview.PhotoSource) -> Void)?

    @ScaledMetric(relativeTo: .headline) private var ringSize = 76
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // At accessibility sizes the text needs the full width: the ring goes above it.
            let ring = CoverageRing(review: review).frame(width: min(ringSize, 110), height: min(ringSize, 110))
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    ring
                    summary
                }
            } else {
                HStack(alignment: .top, spacing: 14) {
                    ring
                    summary
                    Spacer(minLength: 0)
                }
            }
            Button(action: onMakeModel) {
                Text(primaryTitle).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(primaryDisabled)
            ViewThatFits(in: .horizontal) {
                // Both buttons as tall as the taller one when a title wraps.
                HStack(spacing: 10) { secondaryActions }.fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 10) { secondaryActions }
            }
            ForEach(notes, id: \.self) { note in
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
        }
    }

    @ViewBuilder private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(review.headline)
                .font(.headline)
                .foregroundStyle(review.prompts.isEmpty && review.isChecked ? AnyShapeStyle(.green) : AnyShapeStyle(.primary))
            if isCheckingCoverage {
                ProgressView { Text("Placing the cameras…").font(.subheadline) }
                    .controlSize(.small)
            } else if !review.details.isEmpty {
                Text(verbatim: review.detailText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let size = review.size {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { sizeLine(size) }
                    VStack(alignment: .leading, spacing: 4) { sizeLine(size) }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private func sizeLine(_ size: ScanReview.Size) -> some View {
        Text(verbatim: ScanReview.sizeText(size))
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
        Label(ScanReview.sizeSource(size), systemImage: "camera.metering.matrix")
            .font(.caption)
            .foregroundStyle(.blue)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.blue.opacity(0.15), in: .rect(cornerRadius: 8))
    }

    @ViewBuilder private var secondaryActions: some View {
        if let next = review.next, let onNext {
            Button { onNext(next) } label: {
                Text(next == .scanTheBottom ? "Scan the Bottom" : "Another Pass").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        if let onAddPhotos {
            Menu {
                Button("Take Photos", systemImage: "camera") { onAddPhotos(.camera) }
                Button("From Photos", systemImage: "photo.on.rectangle") { onAddPhotos(.library) }
                Button("From Files", systemImage: "folder") { onAddPhotos(.files) }
            } label: {
                Text("Add Photos").frame(maxWidth: .infinity, maxHeight: .infinity)
            } primaryAction: {
                onAddPhotos(.camera)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityHint("Takes more photos. Hold for Photos or Files.")
        }
    }
}

/// A caption on the stage, on glass: "26 photos, placed where they were taken".
struct ScanReviewCaption: View {
    let text: Text
    let systemImage: String

    var body: some View {
        Label { text } icon: { Image(systemName: systemImage) }
            .font(.footnote)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
    }
}

/// The cameras of a photo scan where the poses pass placed them, around the object, seen a
/// little from above; drag to turn. The first photo is at the front, nearest, as the ring
/// names it.
struct PlacedCamerasView: View {
    /// Camera positions, Y up, in the poses pass's frame.
    let cameras: [SIMD3<Double>]
    var center: SIMD3<Double>?

    @State private var turn = 0.0
    @GestureState private var dragTurn = 0.0

    private static let pitch = 25.0 * .pi / 180

    var body: some View {
        Canvas { context, size in
            guard let first = cameras.first else { return }
            let c = center ?? cameras.reduce(.zero, +) / Double(cameras.count)
            let start = atan2(first.z - c.z, first.x - c.x)
            let angle = turn + dragTurn
            let (sinP, cosP) = (sin(Self.pitch), cos(Self.pitch))
            // Seen from the front: a camera towards the first one's left is on the left.
            func project(_ p: SIMD3<Double>) -> (x: Double, y: Double, near: Double) {
                let d = p - c
                let r = (d.x * d.x + d.z * d.z).squareRoot()
                let a = atan2(d.z, d.x) - start + angle
                let x = -r * sin(a), near = r * cos(a)
                return (x, -d.y * cosP + near * sinP, near)
            }
            let points = cameras.map(project)
            let extent = max(points.map { max(abs($0.x), abs($0.y)) }.max() ?? 1, 1e-6)
            let scale = min(size.width, size.height) * 0.42 / extent
            let origin = CGPoint(x: size.width / 2, y: size.height / 2)
            func screen(_ p: (x: Double, y: Double, near: Double)) -> CGPoint {
                CGPoint(x: origin.x + p.x * scale, y: origin.y + p.y * scale)
            }

            // The ring the cameras stand on, at their average height and distance.
            let radius = cameras.map { p -> Double in let d = p - c; return (d.x * d.x + d.z * d.z).squareRoot() }.reduce(0, +) / Double(cameras.count)
            let height = cameras.map { $0.y - c.y }.reduce(0, +) / Double(cameras.count)
            var ring = Path()
            for step in 0...72 {
                let a = Double(step) / 72 * 2 * .pi
                let p = screen((x: -radius * sin(a), y: -height * cosP + radius * cos(a) * sinP, near: 0))
                step == 0 ? ring.move(to: p) : ring.addLine(to: p)
            }
            context.stroke(ring, with: .color(.white.opacity(0.25)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

            // The object at the center, drawn after the cameras behind it and before those in
            // front. Far cameras are dimmer; each has a tick towards the object.
            let objectCenter = screen((x: 0, y: 0, near: 0))
            let objectSize = max(16, radius * scale * 0.28)
            let objectRect = CGRect(x: objectCenter.x - objectSize / 2, y: objectCenter.y - objectSize / 2, width: objectSize, height: objectSize)
            var objectDrawn = false
            for p in points.sorted(by: { $0.near < $1.near }) {
                if !objectDrawn, p.near >= 0 {
                    objectDrawn = true
                    context.draw(Image(systemName: "cube.fill"), in: objectRect)
                }
                let s = screen(p)
                let depth = (p.near / max(radius, 1e-6) + 1) / 2
                let opacity = 0.4 + 0.6 * depth
                let dx = objectCenter.x - s.x, dy = objectCenter.y - s.y
                let length = max((dx * dx + dy * dy).squareRoot(), 1)
                var tick = Path()
                tick.move(to: s)
                tick.addLine(to: CGPoint(x: s.x + dx / length * 12, y: s.y + dy / length * 12))
                context.stroke(tick, with: .color(.white.opacity(opacity * 0.7)), lineWidth: 1.5)
                let dot = 4 + 2 * depth
                context.fill(Path(roundedRect: CGRect(x: s.x - dot, y: s.y - dot * 0.75, width: dot * 2, height: dot * 1.5), cornerRadius: 2),
                             with: .color(.white.opacity(opacity)))
            }
            if !objectDrawn { context.draw(Image(systemName: "cube.fill"), in: objectRect) }
        }
        .contentShape(.rect)
        .gesture(
            DragGesture()
                .updating($dragTurn) { value, state, _ in state = value.translation.width / 120 }
                .onEnded { turn += $0.translation.width / 120 }
        )
        .accessibilityElement()
        .accessibilityLabel("Cameras placed around the object")
        .accessibilityValue(Text("^[\(cameras.count) photo](inflect: true)"))
    }
}
