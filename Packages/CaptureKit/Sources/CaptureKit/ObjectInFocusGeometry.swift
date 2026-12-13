// SPDX-License-Identifier: MPL-2.0
import CoreGraphics
import Foundation
import simd

/// A box around an object standing on a horizontal surface: upright (its height along the
/// world's Y), turned `yaw` radians about Y. Meters, ARKit's world space (Y up).
public struct ObjectBox: Sendable, Equatable {
    /// The middle of the box's footprint, on the surface it stands on.
    public var base: SIMD3<Float>
    /// Width along the box's own x, height along Y, depth along its own z. Width ≥ depth.
    public var size: SIMD3<Float>
    /// The turn about Y from the world's x to the box's width.
    public var yaw: Float

    public init(base: SIMD3<Float>, size: SIMD3<Float>, yaw: Float) {
        self.base = base
        self.size = size
        self.yaw = yaw
    }

    public var center: SIMD3<Float> { base + [0, size.y / 2, 0] }

    /// The box's width and depth directions, in the world.
    public var axes: (width: SIMD3<Float>, depth: SIMD3<Float>) {
        (SIMD3(cos(yaw), 0, sin(yaw)), SIMD3(-sin(yaw), 0, cos(yaw)))
    }

    /// The eight corners: bottom four, then top four, each counterclockwise seen from above.
    /// Corner `i` and `i + 4` share a vertical edge.
    public var corners: [SIMD3<Float>] {
        let (u, v) = axes
        let hu = u * size.x / 2, hv = v * size.z / 2, up = SIMD3<Float>(0, size.y, 0)
        let bottom = [base - hu - hv, base + hu - hv, base + hu + hv, base - hu + hv]
        return bottom + bottom.map { $0 + up }
    }

    /// The twelve edges, as corner indices.
    public static let edges: [(Int, Int)] = [
        (0, 1), (1, 2), (2, 3), (3, 0),
        (4, 5), (5, 6), (6, 7), (7, 4),
        (0, 4), (1, 5), (2, 6), (3, 7),
    ]

    /// The six faces: corner indices and the outward direction (index into `faceNormals`).
    static let faces: [[Int]] = [
        [0, 1, 2, 3], [4, 5, 6, 7],  // bottom, top
        [0, 1, 5, 4], [2, 3, 7, 6],  // −depth, +depth
        [1, 2, 6, 5], [3, 0, 4, 7],  // +width, −width
    ]

    var faceNormals: [SIMD3<Float>] {
        let (u, v) = axes
        return [[0, -1, 0], [0, 1, 0], -v, v, u, -u]
    }

    /// Whether each edge is hidden from `eye`: both faces that meet at it turn away.
    public func hiddenEdges(seenFrom eye: SIMD3<Float>) -> [Bool] {
        let corners = self.corners, normals = faceNormals
        let facing = Self.faces.indices.map { f in
            let middle = Self.faces[f].reduce(SIMD3<Float>.zero) { $0 + corners[$1] } / 4
            return simd_dot(normals[f], eye - middle) > 0
        }
        return Self.edges.map { a, b in
            !Self.faces.indices.contains { f in facing[f] && Self.faces[f].contains(a) && Self.faces[f].contains(b) }
        }
    }

    /// Whether `point` is inside the box grown by `margin` meters on every side.
    public func contains(_ point: SIMD3<Float>, margin: Float = 0) -> Bool {
        let (u, v) = axes
        let d = point - base
        return abs(simd_dot(d, u)) <= size.x / 2 + margin
            && abs(simd_dot(d, v)) <= size.z / 2 + margin
            && d.y >= -margin && d.y <= size.y + margin
    }

    // MARK: Fitting

    /// The smallest upright box around `points` (meters, Y up), standing on `supportY` (the
    /// surface's height) or on the points' lowest. Stray points (depth noise at the mask's
    /// edge, a speck of background) are dropped where they stand apart from the rest by more
    /// than `gap` meters, within the outermost `trim` share on each side; sparse but
    /// continuous points, such as a foreshortened top seen at a low angle, stay.
    /// `nil` with fewer than `minimumPoints`.
    public static func fit(points: [SIMD3<Float>], supportY: Float? = nil, gap: Float = 0.02, trim: Float = 0.05,
                           minimumPoints: Int = 30) -> ObjectBox? {
        guard points.count >= minimumPoints else { return nil }
        let (bottomY, top) = extent(points.map(\.y).sorted(), gap: gap, trim: trim)
        let bottom = supportY ?? bottomY
        guard top > bottom else { return nil }

        // Drop points that stand apart across the surface before turning the footprint.
        let flat = points.map { SIMD2($0.x, $0.z) }
        let middle = SIMD2(median(flat.map(\.x)), median(flat.map(\.y)))
        let (_, reach) = extent(flat.map { simd_distance($0, middle) }.sorted(), gap: gap, trim: 0.2)
        let kept = flat.filter { simd_distance($0, middle) <= reach + 1e-6 }
        guard kept.count >= minimumPoints else { return nil }

        // The footprint: the turn (a rectangle repeats every 90°) with the least area, tried
        // on at most about 1500 of the points.
        let sample = stride(from: 0, to: kept.count, by: max(1, kept.count / 1500)).map { kept[$0] }
        var best: (area: Float, yaw: Float) = (.infinity, 0)
        for step in 0..<90 {
            let yaw = Float(step) * .pi / 180
            let (c, s) = (cos(yaw), sin(yaw))
            var lo = SIMD2<Float>(repeating: .infinity), hi = SIMD2<Float>(repeating: -.infinity)
            for p in sample {
                let q = SIMD2(p.x * c + p.y * s, -p.x * s + p.y * c)
                lo = simd_min(lo, q)
                hi = simd_max(hi, q)
            }
            let area = (hi.x - lo.x) * (hi.y - lo.y)
            if area < best.area - 1e-9 { best = (area, yaw) }
        }

        // Its extents at that turn, without strays.
        let (c, s) = (cos(best.yaw), sin(best.yaw))
        let (a0, a1) = extent(kept.map { $0.x * c + $0.y * s }.sorted(), gap: gap, trim: trim)
        let (b0, b1) = extent(kept.map { -$0.x * s + $0.y * c }.sorted(), gap: gap, trim: trim)
        var width = a1 - a0, depth = b1 - b0, yaw = best.yaw
        let mid = SIMD2((a0 + a1) / 2, (b0 + b1) / 2)
        let base2 = SIMD2(mid.x * c - mid.y * s, mid.x * s + mid.y * c)
        if depth > width {
            swap(&width, &depth)
            yaw += .pi / 2
        }
        return ObjectBox(base: [base2.x, bottom, base2.y], size: [width, top - bottom, depth], yaw: yaw)
    }

    /// The lowest and highest of sorted values, leaving out values at either end that stand
    /// more than `gap` from their neighbour, within the outer `trim` share.
    static func extent(_ sorted: [Float], gap: Float, trim: Float) -> (Float, Float) {
        guard let first = sorted.first, let last = sorted.last else { return (0, 0) }
        let limit = max(1, Int(Float(sorted.count) * trim))
        var lo = 0, hi = sorted.count - 1
        // The innermost big gap in each outer share is where the strays end.
        for i in 0..<min(limit, sorted.count - 1) where sorted[i + 1] - sorted[i] > gap { lo = i + 1 }
        for i in stride(from: sorted.count - 1, to: max(0, sorted.count - 1 - limit), by: -1) where sorted[i] - sorted[i - 1] > gap { hi = i - 1 }
        guard lo <= hi else { return (first, last) }
        return (sorted[lo], sorted[hi])
    }

    static func percentile(_ sorted: [Float], _ p: Float) -> Float {
        guard !sorted.isEmpty else { return 0 }
        let index = min(sorted.count - 1, max(0, Int((Float(sorted.count - 1) * p).rounded())))
        return sorted[index]
    }

    static func median(_ values: [Float]) -> Float { percentile(values.sorted(), 0.5) }
}

/// The object's size as the box gives it, in millimeters, with the tolerance the LiDAR rule
/// allows (`Measuring.lidarToleranceMM`).
public struct ObjectSize: Sendable, Equatable {
    public enum Dimension: Sendable, CaseIterable { case width, depth, height }

    public var widthMM: Double
    public var depthMM: Double
    public var heightMM: Double
    public var toleranceMM: Double
    /// The depth's confidence over the object, which the tolerance was worked out with.
    public var confidence: DepthConfidence

    public init(widthMM: Double, depthMM: Double, heightMM: Double, toleranceMM: Double, confidence: DepthConfidence = .high) {
        self.widthMM = widthMM
        self.depthMM = depthMM
        self.heightMM = heightMM
        self.toleranceMM = toleranceMM
        self.confidence = confidence
    }

    /// - Parameters:
    ///   - cameraDistance: the typical distance from the camera to the object's points, meters.
    ///   - confidence: the depth's confidence over the object.
    public init(box: ObjectBox, cameraDistance: Float, confidence: DepthConfidence) {
        func mm(_ meters: Float) -> Double { (Double(meters) * 10_000).rounded() / 10 }
        self.init(widthMM: mm(box.size.x), depthMM: mm(box.size.z), heightMM: mm(box.size.y),
                  toleranceMM: Measuring.lidarToleranceMM(cameraDistance: cameraDistance, confidence: confidence),
                  confidence: confidence)
    }

    public func value(_ dimension: Dimension) -> Double {
        switch dimension {
        case .width: widthMM
        case .depth: depthMM
        case .height: heightMM
        }
    }

    /// Whether a dimension is too uncertain to use, by the rule every LiDAR reading follows.
    public func isTooUncertain(_ dimension: Dimension) -> Bool {
        Measuring.isTooUncertain(valueMM: value(dimension), toleranceMM: toleranceMM)
    }
}

/// Vision's subject mask over a camera image, in the image's own (sensor) orientation:
/// 0 is background, 1, 2, … are the separate objects it found.
public struct SubjectMask: Sendable, Equatable {
    public var width: Int
    public var height: Int
    public var labels: [UInt8]

    public init(width: Int, height: Int, labels: [UInt8]) {
        precondition(labels.count == width * height, "a label per pixel")
        self.width = width
        self.height = height
        self.labels = labels
    }

    /// The object under a normalized image point (0…1, y down), 0 for none.
    public func label(atNormalized point: SIMD2<Double>) -> UInt8 {
        guard (0...1).contains(point.x), (0...1).contains(point.y) else { return 0 }
        let x = min(width - 1, Int(point.x * Double(width))), y = min(height - 1, Int(point.y * Double(height)))
        return labels[y * width + x]
    }

    /// The objects in the mask.
    public var instances: Set<UInt8> { Set(labels).subtracting([0]) }
}

/// Where a camera puts world points in an image and on screen. ARKit gives the screen
/// mapping as a display transform; frames played in the fake engine are shown turned a
/// quarter and filling a portrait view (`FrameDisplay`).
public struct CameraProjection: Sendable, Equatable {
    public enum Display: Sendable, Equatable {
        /// Turned upright and filling the view, as the fake engine shows frames.
        case portraitFill
        /// As the sensor sees it, filling the view: a phone on its side.
        case landscapeFill
        /// Normalized image to normalized view (ARKit's `displayTransform`).
        case transform(CGAffineTransform)
    }

    public var imageSize: SIMD2<Int>
    public var intrinsics: simd_float3x3
    public var cameraTransform: simd_float4x4
    public var display: Display

    public init(imageSize: SIMD2<Int>, intrinsics: simd_float3x3, cameraTransform: simd_float4x4, display: Display = .portraitFill) {
        self.imageSize = imageSize
        self.intrinsics = intrinsics
        self.cameraTransform = cameraTransform
        self.display = display
    }

    public init(frame: CameraFrame, display: Display = .portraitFill) {
        self.init(imageSize: frame.imageSize, intrinsics: frame.intrinsics, cameraTransform: frame.cameraTransform, display: display)
    }

    public var cameraPosition: SIMD3<Float> {
        SIMD3(cameraTransform.columns.3.x, cameraTransform.columns.3.y, cameraTransform.columns.3.z)
    }

    /// The normalized image point (0…1, y down, may fall outside) and depth of a world point;
    /// `nil` behind the camera. The inverse of `Measuring.unproject`.
    public func normalizedImagePoint(_ world: SIMD3<Float>) -> (point: SIMD2<Double>, depth: Float)? {
        let c = cameraTransform.inverse * SIMD4(world, 1)
        let depth = -c.z
        guard depth > 0.01 else { return nil }
        let fx = intrinsics[0][0], fy = intrinsics[1][1], cx = intrinsics[2][0], cy = intrinsics[2][1]
        let px = fx * c.x / depth + cx, py = cy - fy * c.y / depth
        return (SIMD2(Double(px) / Double(imageSize.x), Double(py) / Double(imageSize.y)), depth)
    }

    /// Where a world point shows in a view of `viewSize`; `nil` behind the camera.
    public func viewPoint(_ world: SIMD3<Float>, viewSize: CGSize) -> CGPoint? {
        guard let (point, _) = normalizedImagePoint(world) else { return nil }
        return viewPoint(normalizedImage: point, viewSize: viewSize)
    }

    public func viewPoint(normalizedImage point: SIMD2<Double>, viewSize: CGSize) -> CGPoint {
        switch display {
        case .portraitFill:
            return FrameDisplay.viewPoint(forNormalizedImage: point, viewSize: viewSize, imageSize: imageSize)
        case .landscapeFill:
            let (iw, ih) = (Double(imageSize.x), Double(imageSize.y))
            let scale = max(Double(viewSize.width) / iw, Double(viewSize.height) / ih)
            return CGPoint(x: point.x * iw * scale + (Double(viewSize.width) - iw * scale) / 2,
                           y: point.y * ih * scale + (Double(viewSize.height) - ih * scale) / 2)
        case .transform(let t):
            let n = CGPoint(x: point.x, y: point.y).applying(t)
            return CGPoint(x: n.x * viewSize.width, y: n.y * viewSize.height)
        }
    }
}

extension FrameDisplay {
    /// Where a normalized image point (0…1, y down) shows in a portrait view: the inverse of
    /// `normalizedImagePoint(forView:viewSize:imageSize:)`.
    public static func viewPoint(forNormalizedImage point: SIMD2<Double>, viewSize: CGSize, imageSize: SIMD2<Int>) -> CGPoint {
        let shownWidth = Double(imageSize.y), shownHeight = Double(imageSize.x)
        guard shownWidth > 0, shownHeight > 0 else { return .zero }
        let scale = max(Double(viewSize.width) / shownWidth, Double(viewSize.height) / shownHeight)
        let rx = (1 - point.y) * shownWidth, ry = point.x * shownHeight
        return CGPoint(x: rx * scale + (Double(viewSize.width) - shownWidth * scale) / 2,
                       y: ry * scale + (Double(viewSize.height) - shownHeight * scale) / 2)
    }
}

/// The object in focus in one frame: its box and size, and points on its outline.
public struct ObjectInFocus: Sendable, Equatable {
    public var box: ObjectBox
    public var size: ObjectSize
    /// World points around the object's silhouette, for drawing its outline.
    public var outline: [SIMD3<Float>]
    /// Its label in the mask it was found in.
    public var instance: UInt8
    /// The typical camera distance to its points, meters.
    public var cameraDistance: Float
    /// The depth points it was fitted to (world, meters), so later frames can add theirs.
    public var points: [SIMD3<Float>]
    /// The height of the surface it stands on, when the depth around it showed one.
    public var supportY: Float?

    public init(box: ObjectBox, size: ObjectSize, outline: [SIMD3<Float>], instance: UInt8, cameraDistance: Float,
                points: [SIMD3<Float>] = [], supportY: Float? = nil) {
        self.box = box
        self.size = size
        self.outline = outline
        self.instance = instance
        self.cameraDistance = cameraDistance
        self.points = points
        self.supportY = supportY
    }

    /// Fits the box again to `points`: this frame's and those of frames before it of the same
    /// object, which see sides this one can't. The size keeps this frame's tolerance.
    public func refitted(to points: [SIMD3<Float>]) -> ObjectInFocus {
        guard let box = ObjectBox.fit(points: points, supportY: supportY ?? self.box.base.y) else { return self }
        var result = self
        result.box = box
        result.size = ObjectSize(box: box, cameraDistance: cameraDistance, confidence: size.confidence)
        result.points = points
        return result
    }

    /// Finds the object in focus in `frame`: the mask's object under `focus` (a world point
    /// the person tapped, or the last object's middle), else the one under the image's middle,
    /// else the biggest. Its points are the frame's depth inside the mask, unprojected as
    /// `Measuring.unproject` does; the surface it stands on is the depth just around it.
    public static func locate(in frame: CameraFrame, mask: SubjectMask, focus: SIMD3<Float>? = nil) -> ObjectInFocus? {
        guard let depth = frame.depth, !mask.instances.isEmpty else { return nil }
        let projection = CameraProjection(frame: frame)

        // Which object.
        var chosen: UInt8 = 0
        if let focus, let (point, _) = projection.normalizedImagePoint(focus) {
            chosen = mask.label(atNormalized: point)
        }
        if chosen == 0 { chosen = mask.label(atNormalized: [0.5, 0.5]) }
        var points: [UInt8: [(SIMD3<Float>, Float, DepthConfidence, SIMD2<Double>)]] = [:]
        var surface: [SIMD3<Float>] = []
        let sx = Double(frame.imageSize.x), sy = Double(frame.imageSize.y)
        for y in 0..<depth.height {
            for x in 0..<depth.width {
                let i = y * depth.width + x
                let meters = depth.meters[i]
                guard meters > 0, meters.isFinite else { continue }
                let n = SIMD2((Double(x) + 0.5) / Double(depth.width), (Double(y) + 0.5) / Double(depth.height))
                let world = Measuring.unproject(pixel: SIMD2(Float(n.x * sx), Float(n.y * sy)), depth: meters,
                                                intrinsics: frame.intrinsics, cameraTransform: frame.cameraTransform)
                let label = mask.label(atNormalized: n)
                if label == 0 {
                    surface.append(world)
                } else {
                    let confidence = depth.confidence.flatMap { DepthConfidence(rawValue: Int($0[i])) } ?? .low
                    points[label, default: []].append((world, meters, confidence, n))
                }
            }
        }
        if chosen == 0 || points[chosen] == nil {
            if let focus {
                // Nearest object to the focus point, by its points' middle.
                chosen = points.min { a, b in
                    simd_distance(middle(a.value.map(\.0)), focus) < simd_distance(middle(b.value.map(\.0)), focus)
                }?.key ?? 0
            } else {
                chosen = points.max { $0.value.count < $1.value.count }?.key ?? 0
            }
        }
        guard let mine = points[chosen] else { return nil }
        let world = mine.map(\.0)

        // The surface: depth outside the mask, near the object's footprint and below its middle.
        let rough = ObjectBox.fit(points: world)
        var supportY: Float?
        if let rough {
            let ring = surface.filter { p in
                rough.contains(p, margin: 0.03) && !rough.contains(p, margin: 0) && p.y < rough.base.y + rough.size.y * 0.25
            }.map(\.y)
            if ring.count >= 10 { supportY = ObjectBox.median(ring) }
        }
        guard let box = ObjectBox.fit(points: world, supportY: supportY.map { min($0, rough?.base.y ?? $0) }) else { return nil }

        let distance = ObjectBox.median(mine.map(\.1))
        let highShare = Double(mine.filter { $0.2 == .high }.count) / Double(mine.count)
        let size = ObjectSize(box: box, cameraDistance: distance, confidence: highShare >= 0.8 ? .high : .medium)
        let outline = hull(mine.map { ($0.3, $0.0) }).map(\.1)
        return ObjectInFocus(box: box, size: size, outline: outline, instance: chosen, cameraDistance: distance,
                             points: world, supportY: supportY ?? box.base.y)
    }

    static func middle(_ points: [SIMD3<Float>]) -> SIMD3<Float> {
        points.reduce(.zero, +) / Float(max(points.count, 1))
    }

    /// The convex hull of 2D points (Andrew's monotone chain), keeping each point's payload.
    static func hull<T>(_ items: [(SIMD2<Double>, T)]) -> [(SIMD2<Double>, T)] {
        let sorted = items.sorted { $0.0.x != $1.0.x ? $0.0.x < $1.0.x : $0.0.y < $1.0.y }
        guard sorted.count > 2 else { return sorted }
        func cross(_ o: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        var lower: [(SIMD2<Double>, T)] = [], upper: [(SIMD2<Double>, T)] = []
        for p in sorted {
            while lower.count >= 2, cross(lower[lower.count - 2].0, lower[lower.count - 1].0, p.0) <= 0 { lower.removeLast() }
            lower.append(p)
        }
        for p in sorted.reversed() {
            while upper.count >= 2, cross(upper[upper.count - 2].0, upper[upper.count - 1].0, p.0) <= 0 { upper.removeLast() }
            upper.append(p)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }

    /// What to draw over a view of `viewSize`: the outline, the box's corners and edges
    /// (hidden ones flagged, to dash), and where the size line goes. `nil` when the box is
    /// behind the camera.
    public func drawing(with projection: CameraProjection, viewSize: CGSize) -> ObjectInFocusDrawing? {
        let corners = box.corners.compactMap { projection.viewPoint($0, viewSize: viewSize) }
        guard corners.count == 8 else { return nil }
        let hidden = box.hiddenEdges(seenFrom: projection.cameraPosition)
        let outlinePoints = outline.compactMap { projection.viewPoint($0, viewSize: viewSize) }
        let outline = Self.hull(outlinePoints.map { (SIMD2(Double($0.x), Double($0.y)), $0) }).map(\.1)
        let bottom = corners.map(\.y).max() ?? 0
        let middle = corners.map(\.x).reduce(0, +) / 8
        return ObjectInFocusDrawing(
            corners: corners,
            edges: ObjectBox.edges.enumerated().map { i, e in .init(from: corners[e.0], to: corners[e.1], hidden: hidden[i]) },
            outline: outline,
            labelAnchor: CGPoint(x: middle, y: bottom)
        )
    }
}

/// The object in focus, laid out on screen.
public struct ObjectInFocusDrawing: Sendable, Equatable {
    public struct Edge: Sendable, Equatable {
        public var from: CGPoint
        public var to: CGPoint
        /// Behind the box from the camera: drawn dashed.
        public var hidden: Bool
    }

    public var corners: [CGPoint]
    public var edges: [Edge]
    public var outline: [CGPoint]
    /// The middle of the box's lowest point on screen: the size line goes just below.
    public var labelAnchor: CGPoint
}
