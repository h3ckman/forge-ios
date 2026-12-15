// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// What sits under a capture screen's overlays (`docs/plans/gallery-capture.md` §2, "How a capture
// screen is layered"). In the app it's the camera, which CaptureKit owns. Here it's either a
// placeholder that says plainly where the camera goes, or a generated desk scene, drawn in code
// so it's ours, needs no assets and draws the same in every snapshot.

public extension View {
    /// A capture surface: always dark, whatever the app's appearance, as Camera and Measure are
    /// (`docs/ui-rules.md` rule 48). Glass, symbols and text inside take their dark look from it.
    func captureSurface() -> some View {
        environment(\.colorScheme, .dark)
            .background(.black)
    }
}

// MARK: - Where the camera sits

/// Marks where the live camera sits under a capture screen's overlays, for previews and the
/// Gallery, which never ask for the camera. A neutral dark field with a dashed frame and a line
/// saying what goes there, so nobody mistakes it for a picture.
public struct CameraPlaceholder: View {
    private let title: Text?
    private let detail: Text?

    public init(title: Text? = nil, detail: Text? = nil) {
        self.title = title
        self.detail = detail
    }

    public var body: some View {
        ZStack {
            Rectangle().fill(Color(white: 0.09))
            Canvas { context, size in
                var hatch = Path()
                let step = Tokens.Spacing.xl
                var x = -size.height
                while x < size.width {
                    hatch.move(to: CGPoint(x: x, y: size.height))
                    hatch.addLine(to: CGPoint(x: x + size.height, y: 0))
                    x += step
                }
                context.stroke(hatch, with: .color(.white.opacity(0.035)), lineWidth: 1)
            }
            RoundedRectangle(cornerRadius: Tokens.Radius.xl)
                .strokeBorder(.white.opacity(0.28), style: StrokeStyle(lineWidth: 1.5, dash: [Tokens.Spacing.s, Tokens.Spacing.xs]))
                .padding(Tokens.Spacing.l)
            VStack(spacing: Tokens.Spacing.xs) {
                Image(systemName: "camera.viewfinder")
                    .font(.largeTitle)
                    .symbolRenderingMode(.hierarchical)
                (title ?? Text("The camera sits here", bundle: .module, comment: "Camera placeholder: marks where the live camera goes"))
                    .textRole(.header)
                    .font(.headline)
                (detail ?? Text("The live camera in the app; nothing is recorded here.", bundle: .module,
                                comment: "Camera placeholder: the line under its title"))
                    .textRole(.caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(.white.opacity(0.7))
            .padding(Tokens.Spacing.xxl)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The viewpoint: the seam between the world and the screen

/// Where the camera looks from, around the subject on the desk. CaptureKit fills it from ARKit's
/// camera; previews and the Gallery move a small pinhole camera around the generated scene.
/// Overlays never see the world, only the screen points `CaptureScene.project` gives them.
public struct CaptureViewpoint: Sendable, Equatable {
    /// Degrees around the subject; 0 looks at its front.
    public var yaw: Double
    /// Degrees above the desk.
    public var elevation: Double
    /// Millimeters from the subject.
    public var distance: Double
    /// The lens's zoom factor, 1 at the main camera.
    public var zoom: Double

    public init(yaw: Double = -24, elevation: Double = 36, distance: Double = 260, zoom: Double = 1) {
        self.yaw = yaw
        self.elevation = elevation
        self.distance = distance
        self.zoom = zoom
    }

    public static let standard = CaptureViewpoint()

    /// A phone held in the hand: a slow drift of a degree or two around `base`.
    public static func handheld(_ time: Double, around base: CaptureViewpoint = .standard) -> CaptureViewpoint {
        var view = base
        view.yaw += sin(time * 0.31) * 1.8 + sin(time * 0.83) * 0.5
        view.elevation += sin(time * 0.47 + 1) * 1.2
        view.distance += sin(time * 0.23 + 2) * 6
        return view
    }

    /// Walking around the subject, one turn every `period` seconds.
    public static func orbit(_ time: Double, period: Double = 30, around base: CaptureViewpoint = .standard) -> CaptureViewpoint {
        var view = base
        view.yaw += time / period * 360
        view.elevation += sin(time / period * .pi * 4) * 6
        return view
    }
}

/// The generated scene's geometry: a 2×1 storage bin (84 × 42 × 35 mm) on a cutting mat, in
/// millimeters with Z up and the bin's base centered on the origin, and the projection overlays
/// use to land on it.
public enum CaptureScene {
    public typealias Point3 = SIMD3<Double>

    /// The bin's size: width, depth, height.
    public static let subjectSize = Point3(84, 42, 35)

    /// The bin's corners: the bottom four counterclockwise from front left, then the top four
    /// in the same order.
    public static let subjectCorners: [Point3] = {
        let w = subjectSize.x / 2, d = subjectSize.y / 2, h = subjectSize.z
        let base = [Point3(-w, -d, 0), Point3(w, -d, 0), Point3(w, d, 0), Point3(-w, d, 0)]
        return base + base.map { Point3($0.x, $0.y, h) }
    }()

    /// The bin's twelve edges, as pairs of corner indices.
    public static let subjectEdges: [(Int, Int)] = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4),
                                                     (0, 4), (1, 5), (2, 6), (3, 7)]

    /// The point the camera aims at.
    static let target = Point3(0, 0, 14)

    /// The camera's position and axes for a viewpoint.
    struct Camera {
        let position: Point3
        let forward: Point3
        let right: Point3
        let up: Point3

        init(_ view: CaptureViewpoint) {
            let yaw = view.yaw * .pi / 180, elevation = view.elevation * .pi / 180
            position = target + view.distance * Point3(sin(yaw) * cos(elevation), -cos(yaw) * cos(elevation), sin(elevation))
            forward = normalized(target - position)
            right = normalized(cross(forward, Point3(0, 0, 1)))
            up = cross(right, forward)
        }

        /// The point in the camera's space: x right, y up, z ahead.
        func local(_ point: Point3) -> Point3 {
            let v = point - position
            return Point3(dot(v, right), dot(v, up), dot(v, forward))
        }
    }

    /// The nearest a point can be and still be drawn, in millimeters ahead of the lens.
    static let nearPlane = 20.0

    static func focalLength(_ view: CaptureViewpoint, size: CGSize) -> Double {
        1.1 * min(size.width, size.height) * view.zoom
    }

    static func screen(_ local: Point3, focal: Double, size: CGSize) -> CGPoint {
        CGPoint(x: size.width / 2 + focal * local.x / local.z, y: size.height / 2 - focal * local.y / local.z)
    }

    /// Where a point in the world lands on a screen of `size`; nil when it's behind the lens.
    public static func project(_ point: Point3, from view: CaptureViewpoint, in size: CGSize) -> CGPoint? {
        let local = Camera(view).local(point)
        guard local.z > nearPlane else { return nil }
        return screen(local, focal: focalLength(view, size: size), size: size)
    }

    /// Millimeters from the lens to a point.
    public static func distance(to point: Point3, from view: CaptureViewpoint) -> Double {
        length(point - Camera(view).position)
    }

    /// The bin's corners on the screen, and the ones the bin itself hides (its far bottom corner,
    /// usually), so a box drawn around it can dash the edges you can't see.
    public static func subjectBox(from view: CaptureViewpoint, in size: CGSize) -> (corners: [CGPoint], hidden: Set<Int>) {
        let camera = Camera(view)
        let corners = subjectCorners.map { project($0, from: view, in: size) ?? .zero }
        let distances = subjectCorners.map { length($0 - camera.position) }
        let farthest = distances.indices.max { distances[$0] < distances[$1] } ?? 0
        // Seen from above, the far bottom corner is behind the bin; from below the desk, nothing is.
        return (corners, view.elevation > 2 ? [farthest] : [])
    }

    /// A polygon in the world as a path on the screen, cut at the near plane.
    static func path(_ polygon: [Point3], camera: Camera, focal: Double, size: CGSize) -> Path? {
        let local = polygon.map(camera.local)
        var clipped: [Point3] = []
        for index in local.indices {
            let a = local[index], b = local[(index + 1) % local.count]
            if a.z > nearPlane { clipped.append(a) }
            if (a.z > nearPlane) != (b.z > nearPlane) {
                let t = (nearPlane - a.z) / (b.z - a.z)
                clipped.append(a + (b - a) * t)
            }
        }
        guard clipped.count >= 3 else { return nil }
        var path = Path()
        path.addLines(clipped.map { screen($0, focal: focal, size: size) })
        path.closeSubpath()
        return path
    }

    /// A line in the world as a path on the screen, cut at the near plane.
    static func segment(_ a: Point3, _ b: Point3, camera: Camera, focal: Double, size: CGSize) -> Path? {
        var p = camera.local(a), q = camera.local(b)
        if p.z <= nearPlane && q.z <= nearPlane { return nil }
        if p.z <= nearPlane { p = p + (q - p) * ((nearPlane - p.z) / (q.z - p.z)) }
        if q.z <= nearPlane { q = q + (p - q) * ((nearPlane - q.z) / (p.z - q.z)) }
        return Path { $0.move(to: screen(p, focal: focal, size: size)); $0.addLine(to: screen(q, focal: focal, size: size)) }
    }
}

fileprivate func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }
fileprivate func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
    SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}
fileprivate func length(_ a: SIMD3<Double>) -> Double { dot(a, a).squareRoot() }
fileprivate func normalized(_ a: SIMD3<Double>) -> SIMD3<Double> { a / max(length(a), .ulpOfOne) }

// MARK: - The generated feed

/// A phone camera's picture, drawn in code: a printed storage bin on a cutting mat on a desk,
/// under a window's light, with sensor grain. It stands in for the camera in previews and the
/// Gallery, so nothing of anyone else's is ever shown. The overlays land on it through
/// `CaptureScene.project` with the same viewpoint.
///
/// Live, it drifts like a phone held in the hand (`TimelineView`); with `viewpoint` it's one
/// still frame from there, the same every time, for cards and snapshots.
public struct CaptureFeed: View {
    /// How the room looks to the camera.
    public enum Condition: String, CaseIterable, Sendable, Identifiable {
        /// Daylight from a window: the usual.
        case daylight
        /// A dim room: dark and grainy, the "more light" case.
        case dim
        /// Too bright: the window blows out the top of the picture.
        case bright
        /// The phone moving too fast: everything smeared.
        case motionBlur
        public var id: String { rawValue }
    }

    /// What's drawn over the picture from the scene's depth: placeholder art for CaptureKit's
    /// RealityKit renderers, in the kit's look.
    public enum Overlay: Sendable, Equatable {
        case none
        /// The LiDAR mesh as a wireframe, banded by distance.
        case mesh(CaptureMeshLook = .standard)
        /// Depth as color, near warm and far cool, with low confidence hatched.
        case depth(showsConfidence: Bool = true)
    }

    private let condition: Condition
    private let overlay: Overlay
    private let viewpoint: CaptureViewpoint?
    private let zoom: Double
    private let coverage: Double

    /// - Parameters:
    ///   - viewpoint: one still frame from here; nil drifts like a handheld phone.
    ///   - zoom: the lens's zoom factor, applied to a drifting feed.
    ///   - coverage: how much of the desk the mesh has seen, 0…1.
    public init(condition: Condition = .daylight, overlay: Overlay = .none, viewpoint: CaptureViewpoint? = .standard,
                zoom: Double = 1, coverage: Double = 1) {
        self.condition = condition
        self.overlay = overlay
        self.viewpoint = viewpoint
        self.zoom = zoom
        self.coverage = coverage
    }

    public var body: some View {
        Group {
            if let viewpoint {
                frame(viewpoint, time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
                    frame(CaptureViewpoint.handheld(time, around: CaptureViewpoint(zoom: zoom)), time: time)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Camera picture of a storage bin on a desk", bundle: .module,
                                 comment: "Generated capture feed: what VoiceOver reads for the picture"))
        .accessibilityAddTraits(.isImage)
    }

    private func frame(_ view: CaptureViewpoint, time: Double) -> some View {
        Canvas { context, size in
            var scene = CaptureFeedDrawing(view: view, condition: condition, time: time, size: size)
            scene.draw(&context)
            switch overlay {
            case .none: break
            case .mesh(let look): scene.drawMesh(&context, look: look, coverage: coverage)
            case .depth(let confidence): scene.drawDepth(&context, showsConfidence: confidence)
            }
            scene.drawSensor(&context)
        }
    }
}

/// How the LiDAR mesh is drawn over the feed. CaptureKit maps the same values onto its
/// RealityKit renderer's material, so the Gallery's placeholder and the real mesh match.
public struct CaptureMeshLook: Sendable, Equatable {
    /// The wire's width in points.
    public var lineWidth: Double
    /// The wire's opacity nearest the camera, and at the far edge of what's been seen.
    public var nearOpacity: Double
    public var farOpacity: Double
    /// How many distance bands the wire steps through, near to far.
    public var bands: Int
    /// Dots at the mesh's vertices on the subject, so it reads as the thing being measured.
    public var dotsOnSubject: Bool

    public init(lineWidth: Double = 0.8, nearOpacity: Double = 0.85, farOpacity: Double = 0.15, bands: Int = 4,
                dotsOnSubject: Bool = true) {
        self.lineWidth = lineWidth
        self.nearOpacity = nearOpacity
        self.farOpacity = farOpacity
        self.bands = max(1, bands)
        self.dotsOnSubject = dotsOnSubject
    }

    public static let standard = CaptureMeshLook()
    /// Fainter and thinner, for while the person is aiming rather than checking coverage.
    public static let quiet = CaptureMeshLook(lineWidth: 0.5, nearOpacity: 0.45, farOpacity: 0.08, bands: 3, dotsOnSubject: false)
}

/// Draws one frame of the desk scene. Colors here are the room's, never the theme's: the feed
/// is content (rule 48).
struct CaptureFeedDrawing {
    typealias Point3 = SIMD3<Double>

    let view: CaptureViewpoint
    let condition: CaptureFeed.Condition
    let time: Double
    let size: CGSize
    let camera: CaptureScene.Camera
    let focal: Double
    static let light = normalized(Point3(-0.45, -0.55, 0.75))

    init(view: CaptureViewpoint, condition: CaptureFeed.Condition, time: Double, size: CGSize) {
        self.view = view
        self.condition = condition
        self.time = time
        self.size = size
        camera = CaptureScene.Camera(view)
        focal = CaptureScene.focalLength(view, size: size)
    }

    private func path(_ polygon: [Point3]) -> Path? { CaptureScene.path(polygon, camera: camera, focal: focal, size: size) }
    private func point(_ p: Point3) -> CGPoint? { CaptureScene.project(p, from: view, in: size) }

    mutating func draw(_ context: inout GraphicsContext) {
        let blur = condition == .motionBlur
        if blur {
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: max(3, size.width * 0.012)))
                drawRoom(&layer)
            }
        } else {
            drawRoom(&context)
        }
        switch condition {
        case .dim:
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.02, green: 0.015, blue: 0.0).opacity(0.62)))
        case .bright:
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [.white.opacity(0.85), .white.opacity(0.25), .clear]),
                                               startPoint: .zero, endPoint: CGPoint(x: size.width * 0.2, y: size.height * 0.75)))
        default: break
        }
    }

    private func drawRoom(_ context: inout GraphicsContext) {
        let w = size.width, h = size.height
        // The wall behind the desk.
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Color(red: 0.62, green: 0.6, blue: 0.56), Color(red: 0.34, green: 0.32, blue: 0.29)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // The window's light on the wall.
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.97, blue: 0.9).opacity(0.55), .clear]),
                                           center: CGPoint(x: w * 0.1, y: 0), startRadius: 0, endRadius: max(w, h) * 0.8))

        // The desk: oak, lit from the window.
        if let desk = path([Point3(-900, -700, 0), Point3(900, -700, 0), Point3(900, 520, 0), Point3(-900, 520, 0)]) {
            context.fill(desk, with: .linearGradient(Gradient(colors: [Color(red: 0.55, green: 0.38, blue: 0.22), Color(red: 0.71, green: 0.52, blue: 0.32)]),
                                                     startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: w, y: h)))
            var grain = SeededRandom(seed: 11)
            for _ in 0..<26 {
                let x = -900 + grain.next() * 1800
                if let line = CaptureScene.segment(Point3(x, -700, 0), Point3(x + 40 - grain.next() * 80, 520, 0), camera: camera, focal: focal, size: size) {
                    context.stroke(line, with: .color(Color(red: 0.3, green: 0.18, blue: 0.08).opacity(0.12 + grain.next() * 0.1)),
                                   lineWidth: 0.6 + grain.next() * 1.4)
                }
            }
        }

        // The cutting mat with its grid, which gives the picture a scale.
        let mat = (x: 230.0, near: -150.0, far: 190.0)
        if let matPath = path([Point3(-mat.x, mat.near, 0), Point3(mat.x, mat.near, 0), Point3(mat.x, mat.far, 0), Point3(-mat.x, mat.far, 0)]) {
            context.fill(matPath, with: .color(Color(red: 0.11, green: 0.31, blue: 0.24)))
            var x = -mat.x + 10
            while x < mat.x {
                let major = Int(x.rounded()) % 50 == 0
                if let line = CaptureScene.segment(Point3(x, mat.near, 0.1), Point3(x, mat.far, 0.1), camera: camera, focal: focal, size: size) {
                    context.stroke(line, with: .color(.white.opacity(major ? 0.32 : 0.11)), lineWidth: major ? 1 : 0.5)
                }
                x += 10
            }
            var y = mat.near + 10
            while y < mat.far {
                let major = Int((y - mat.near).rounded()) % 50 == 0
                if let line = CaptureScene.segment(Point3(-mat.x, y, 0.1), Point3(mat.x, y, 0.1), camera: camera, focal: focal, size: size) {
                    context.stroke(line, with: .color(.white.opacity(major ? 0.32 : 0.11)), lineWidth: major ? 1 : 0.5)
                }
                y += 10
            }
            context.stroke(matPath, with: .color(Color(red: 0.05, green: 0.16, blue: 0.12)), lineWidth: 1.5)
        }

        drawShadow(&context)
        drawSubject(&context)
    }

    /// The bin's shadow on the mat, away from the window.
    private func drawShadow(_ context: inout GraphicsContext) {
        let light = Self.light
        var points = CaptureScene.subjectCorners.map { corner -> CGPoint in
            let ground = corner - light * (corner.z / light.z)
            return CGPoint(x: ground.x, y: ground.y)
        }
        points = convexHull(points)
        guard let shadow = path(points.map { Point3($0.x, $0.y, 0.2) }) else { return }
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: max(2, focal * 0.012)))
            layer.fill(shadow, with: .color(.black.opacity(0.42)))
        }
    }

    private static let filament = (0.16, 0.62, 0.6)

    private func shade(_ normal: Point3, _ boost: Double = 1) -> Color {
        let light = 0.38 + 0.62 * max(0, dot(normal, Self.light))
        let c = Self.filament
        return Color(red: min(1, c.0 * light * boost), green: min(1, c.1 * light * boost), blue: min(1, c.2 * light * boost))
    }

    /// The bin's visible faces, an open top with its far inner wall, and its print lines.
    private func drawSubject(_ context: inout GraphicsContext) {
        let c = CaptureScene.subjectCorners
        let faces: [([Int], Point3)] = [([0, 1, 5, 4], Point3(0, -1, 0)), ([1, 2, 6, 5], Point3(1, 0, 0)),
                                        ([2, 3, 7, 6], Point3(0, 1, 0)), ([3, 0, 4, 7], Point3(-1, 0, 0))]
        for (indices, normal) in faces {
            let center = indices.map { c[$0] }.reduce(Point3.zero, +) / 4
            guard dot(normal, camera.position - center) > 0, let face = path(indices.map { c[$0] }) else { continue }
            context.fill(face, with: .color(shade(normal)))
            // Layer lines, every 2 mm: it reads as printed.
            var z = 2.0
            while z < CaptureScene.subjectSize.z {
                let a = c[indices[0]], b = c[indices[1]]
                if let line = CaptureScene.segment(Point3(a.x, a.y, z), Point3(b.x, b.y, z), camera: camera, focal: focal, size: size) {
                    context.stroke(line, with: .color(.black.opacity(0.09)), lineWidth: 0.5)
                }
                z += 2
            }
            context.stroke(face, with: .color(.black.opacity(0.25)), lineWidth: 0.6)
        }
        // The top: the rim, then the opening and the inner wall seen through it.
        guard camera.position.z > CaptureScene.subjectSize.z, let top = path(Array(c[4...7])) else { return }
        context.fill(top, with: .color(shade(Point3(0, 0, 1), 1.12)))
        let wall = 2.4, h = CaptureScene.subjectSize.z
        let inner = c[4...7].map { Point3($0.x - wall * ($0.x > 0 ? 1 : -1), $0.y - wall * ($0.y > 0 ? 1 : -1), h) }
        guard let opening = path(inner) else { return }
        context.fill(opening, with: .color(shade(Point3(0, 0, 1), 0.35)))
        context.drawLayer { layer in
            layer.clip(to: opening)
            let floor = inner.map { Point3($0.x, $0.y, 4) }
            for (index, normal) in [(0, Point3(0, 1, 0)), (1, Point3(-1, 0, 0)), (2, Point3(0, -1, 0)), (3, Point3(1, 0, 0))] {
                let a = index, b = (index + 1) % 4
                let wallPolygon = [inner[a], inner[b], floor[b], floor[a]]
                let center = wallPolygon.reduce(Point3.zero, +) / 4
                guard dot(normal, camera.position - center) > 0, let face = path(wallPolygon) else { continue }
                layer.fill(face, with: .color(shade(normal, 0.8)))
            }
        }
        context.stroke(opening, with: .color(.black.opacity(0.3)), lineWidth: 0.6)
    }

    // MARK: Mesh and depth

    /// Distances that map to the depth colors' ends, in millimeters.
    private static let nearDepth = 150.0, farDepth = 620.0

    /// The desk cells the mesh and depth draw: a square grid around the bin, out to `radius`.
    private func deskCells(step: Double, radius: Double) -> [[Point3]] {
        var cells: [[Point3]] = []
        var jitter = SeededRandom(seed: 3)
        var x = -radius
        while x < radius {
            var y = -radius * 0.7
            while y < radius {
                let inBin = abs(x + step / 2) < CaptureScene.subjectSize.x / 2 + step / 2 && abs(y + step / 2) < CaptureScene.subjectSize.y / 2 + step / 2
                if !inBin && (x * x + y * y) < radius * radius {
                    let j = (jitter.next() - 0.5) * step * 0.25
                    cells.append([Point3(x + j, y, 0.3), Point3(x + step, y + j, 0.3), Point3(x + step, y + step, 0.3), Point3(x, y + step - j, 0.3)])
                }
                y += step
            }
            x += step
        }
        return cells
    }

    func drawMesh(_ context: inout GraphicsContext, look: CaptureMeshLook, coverage: Double) {
        let radius = 80 + 230 * min(max(coverage, 0), 1)
        let near = CaptureScene.distance(to: CaptureScene.target, from: view) * 0.7
        let far = near + 420
        func opacity(_ point: Point3) -> Double {
            let fraction = min(max((CaptureScene.distance(to: point, from: view) - near) / (far - near), 0), 0.999)
            let band = floor(fraction * Double(look.bands)) / Double(max(1, look.bands - 1))
            let edge = max(0, 1 - max(0, length(Point3(point.x, point.y, 0)) - radius * 0.75) / (radius * 0.25))
            return (look.nearOpacity + (look.farOpacity - look.nearOpacity) * min(band, 1)) * edge
        }
        for cell in deskCells(step: 22, radius: radius) {
            let center = cell.reduce(Point3.zero, +) / 4
            let alpha = opacity(center)
            guard alpha > 0.01 else { continue }
            var wire = Path()
            for (a, b) in [(0, 1), (1, 2), (0, 2), (0, 3)] {
                if let line = CaptureScene.segment(cell[a], cell[b], camera: camera, focal: focal, size: size) { wire.addPath(line) }
            }
            context.stroke(wire, with: .color(.white.opacity(alpha)), lineWidth: look.lineWidth)
        }
        // The bin, finer: four by three on each visible side, and the rim.
        let c = CaptureScene.subjectCorners
        for (indices, normal) in [([0, 1, 5, 4], Point3(0, -1, 0)), ([1, 2, 6, 5], Point3(1, 0, 0)), ([2, 3, 7, 6], Point3(0, 1, 0)),
                                  ([3, 0, 4, 7], Point3(-1, 0, 0)), ([4, 5, 6, 7], Point3(0, 0, 1))] {
            let quad = indices.map { c[$0] }
            let center = quad.reduce(Point3.zero, +) / 4
            guard dot(normal, camera.position - center) > 0 else { continue }
            let alpha = min(1, opacity(center) * 1.25)
            var wire = Path()
            var dots: [CGPoint] = []
            let columns = 4, rows = 3
            func at(_ u: Double, _ v: Double) -> Point3 {
                let bottom = quad[0] + (quad[1] - quad[0]) * u, top = quad[3] + (quad[2] - quad[3]) * u
                return bottom + (top - bottom) * v
            }
            for i in 0...columns {
                for j in 0...rows {
                    let u = Double(i) / Double(columns), v = Double(j) / Double(rows)
                    if i < columns, let line = CaptureScene.segment(at(u, v), at(u + 1 / Double(columns), v), camera: camera, focal: focal, size: size) { wire.addPath(line) }
                    if j < rows, let line = CaptureScene.segment(at(u, v), at(u, v + 1 / Double(rows)), camera: camera, focal: focal, size: size) { wire.addPath(line) }
                    if i < columns, j < rows,
                       let line = CaptureScene.segment(at(u, v), at(u + 1 / Double(columns), v + 1 / Double(rows)), camera: camera, focal: focal, size: size) { wire.addPath(line) }
                    if let p = point(at(u, v)) { dots.append(p) }
                }
            }
            context.stroke(wire, with: .color(.white.opacity(alpha)), lineWidth: look.lineWidth * 1.2)
            if look.dotsOnSubject {
                let r = look.lineWidth * 1.8
                for p in dots { context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(alpha))) }
            }
        }
    }

    /// Depth as the heat scale's colors, near warm and far cool (a product color, rule 32), at an
    /// opacity so the picture still shows; low confidence (beyond the sensor's range, and at the
    /// bin's silhouette) hatched, so it isn't told by color alone (rule 42).
    func drawDepth(_ context: inout GraphicsContext, showsConfidence: Bool) {
        let stops = Tokens.Brand.Temperature.all.map { $0.dark }.reversed().map { ($0.red, $0.green, $0.blue) }
        func color(_ distance: Double) -> Color {
            let f = min(max((distance - Self.nearDepth) / (Self.farDepth - Self.nearDepth), 0), 1) * Double(stops.count - 1)
            let i = min(Int(f), stops.count - 2), t = f - Double(i)
            let a = stops[i], b = stops[i + 1]
            return Color(red: a.0 + (b.0 - a.0) * t, green: a.1 + (b.1 - a.1) * t, blue: a.2 + (b.2 - a.2) * t)
        }
        context.drawLayer { layer in
            layer.opacity = 0.62
            for cell in deskCells(step: 18, radius: 420) {
                guard let quad = path(cell) else { continue }
                let center = cell.reduce(Point3.zero, +) / 4
                layer.fill(quad, with: .color(color(CaptureScene.distance(to: center, from: view))))
            }
            let c = CaptureScene.subjectCorners
            for (indices, normal) in [([0, 1, 5, 4], Point3(0, -1, 0)), ([1, 2, 6, 5], Point3(1, 0, 0)), ([2, 3, 7, 6], Point3(0, 1, 0)),
                                      ([3, 0, 4, 7], Point3(-1, 0, 0)), ([4, 5, 6, 7], Point3(0, 0, 1))] {
                let quad = indices.map { c[$0] }
                let center = quad.reduce(Point3.zero, +) / 4
                guard dot(normal, camera.position - center) > 0, let face = path(quad) else { continue }
                let distances = quad.map { CaptureScene.distance(to: $0, from: view) }
                guard let nearest = distances.indices.min(by: { distances[$0] < distances[$1] }),
                      let farthest = distances.indices.max(by: { distances[$0] < distances[$1] }),
                      let from = point(quad[nearest]), let to = point(quad[farthest]) else { continue }
                layer.fill(face, with: .linearGradient(Gradient(colors: [color(distances[nearest]), color(distances[farthest])]),
                                                       startPoint: from, endPoint: to))
            }
        }
        guard showsConfidence else { return }
        // Low confidence: past the sensor's reliable range, and a band along the bin's outline.
        var unsure = Path()
        for cell in deskCells(step: 18, radius: 420) where CaptureScene.distance(to: cell[0], from: view) > Self.farDepth * 0.92 {
            if let quad = path(cell) { unsure.addPath(quad) }
        }
        let box = CaptureScene.subjectBox(from: view, in: size)
        for (a, b) in CaptureScene.subjectEdges where !box.hidden.contains(a) && !box.hidden.contains(b) {
            unsure.addPath(Path { $0.move(to: box.corners[a]); $0.addLine(to: box.corners[b]) }
                .strokedPath(StrokeStyle(lineWidth: max(4, focal * 0.02))))
        }
        context.drawLayer { layer in
            layer.clip(to: unsure)
            var hatch = Path()
            var x = -size.height
            while x < size.width {
                hatch.move(to: CGPoint(x: x, y: size.height))
                hatch.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += 5
            }
            layer.fill(unsure, with: .color(.black.opacity(0.35)))
            layer.stroke(hatch, with: .color(.white.opacity(0.55)), lineWidth: 1)
        }
    }

    /// Grain that changes every frame, more of it in the dark, and darker corners.
    func drawSensor(_ context: inout GraphicsContext) {
        let w = size.width, h = size.height
        var grain = SeededRandom(seed: UInt64(max(0, Int(time * 30) % 100_000)))
        let specks = condition == .dim ? 900 : 220
        for _ in 0..<specks {
            let x = grain.next() * w, y = grain.next() * h, s = 0.8 + grain.next() * 1.4
            context.fill(Path(CGRect(x: x, y: y, width: s, height: s)),
                         with: .color((grain.next() > 0.5 ? Color.white : .black).opacity(0.04 + grain.next() * (condition == .dim ? 0.16 : 0.07))))
        }
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.4)]),
                                           center: CGPoint(x: w / 2, y: h / 2), startRadius: min(w, h) * 0.4, endRadius: max(w, h) * 0.8))
    }
}

/// The convex hull of points, counterclockwise (Andrew's monotone chain).
fileprivate func convexHull(_ points: [CGPoint]) -> [CGPoint] {
    let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
    guard sorted.count > 2 else { return sorted }
    func turn(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> Double { (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x) }
    var lower: [CGPoint] = [], upper: [CGPoint] = []
    for p in sorted {
        while lower.count >= 2, turn(lower[lower.count - 2], lower[lower.count - 1], p) <= 0 { lower.removeLast() }
        lower.append(p)
    }
    for p in sorted.reversed() {
        while upper.count >= 2, turn(upper[upper.count - 2], upper[upper.count - 1], p) <= 0 { upper.removeLast() }
        upper.append(p)
    }
    return Array(lower.dropLast() + upper.dropLast())
}

// MARK: - Depth legend

/// The key to the depth overlay: the heat scale as a bar from near to far, its ends labeled, and
/// a hatched swatch for low confidence. On glass, as part of the control layer (rule 33).
public struct DepthLegend: View {
    private let near: Text
    private let far: Text
    private let lowConfidence: Text?

    public init(near: Text, far: Text, lowConfidence: Text? = nil) {
        self.near = near
        self.far = far
        self.lowConfidence = lowConfidence
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            LinearGradient(colors: HeatScale.colors.reversed(), startPoint: .leading, endPoint: .trailing)
                .frame(height: Tokens.Spacing.s)
                .clipShape(.capsule)
            HStack {
                near
                Spacer(minLength: Tokens.Spacing.l)
                far
            }
            .textRole(.number)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            if let lowConfidence {
                Label {
                    lowConfidence.textRole(.caption).font(.caption2)
                } icon: {
                    Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.35)))
                        var hatch = Path()
                        var x = -size.height
                        while x < size.width {
                            hatch.move(to: CGPoint(x: x, y: size.height))
                            hatch.addLine(to: CGPoint(x: x + size.height, y: 0))
                            x += 4
                        }
                        context.stroke(hatch, with: .color(.white.opacity(0.7)), lineWidth: 1)
                    }
                    .frame(width: Tokens.Spacing.l, height: Tokens.Spacing.s * 1.5)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.s / 2))
                }
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        .frame(maxWidth: Tokens.Size.inspectorWidth * 0.75)
        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}
