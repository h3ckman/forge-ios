// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3D
import simd

public enum GizmoMode: String, CaseIterable, Sendable, Identifiable {
    case move, rotate, scale
    public var id: Self { self }
}

public enum Axis: Int, CaseIterable, Sendable, Hashable {
    case x, y, z
    public var unit: SIMD3<Double> {
        switch self {
        case .x: [1, 0, 0]
        case .y: [0, 1, 0]
        case .z: [0, 0, 1]
        }
    }
    public var name: String { ["X", "Y", "Z"][rawValue] }
}

/// The part of the gizmo (or the object) a drag grabbed.
public enum GizmoHandle: Hashable, Sendable {
    /// Move along a world axis (X or Y: objects stay on the bed, so there's no Z arrow).
    case moveAxis(Axis)
    /// Drag the object itself across the bed.
    case body
    /// Rotate about a world axis.
    case ring(Axis)
    /// Scale along one of the object's own axes.
    case scaleAxis(Axis)
    /// Scale evenly.
    case scaleUniform
}

/// Where the gizmo's handles are on screen: arms a fixed number of points long whatever the
/// zoom, and 44-point hit targets (forge docs/ui-design.md, "Targets and accessibility").
public struct GizmoLayout: Sendable {
    public static let armPoints = 84.0
    public static let hitRadius = 22.0

    public var center: SIMD3<Double>
    /// Arm length in mm at the current zoom.
    public var armLength: Double
    /// The object's own axes (for scale handles).
    public var objectRotation: simd_quatd
    /// Half the object's size along the world axes, and along its own (scaled) axes.
    public var halfExtent: SIMD3<Double>
    public var localHalfExtent: SIMD3<Double>

    public init?(object: PlateObject, camera: ViewportCamera, viewport: CGSize) {
        let b = object.worldBounds
        let c = b.center
        guard let projected = camera.project(SIMD3<Float>(c), in: viewport) else { return nil }
        center = c
        armLength = Double(camera.worldPerPoint(atDepth: projected.depth, viewHeight: viewport.height)) * Self.armPoints
        objectRotation = object.transform.rotation
        halfExtent = b.size / 2
        localHalfExtent = object.mesh.bounds.size / 2 * simd_abs(object.transform.scale)
    }

    /// Where an arm starts and ends: outside the object (like OrcaSlicer's arrows), so a
    /// finger on the object grabs the object, not a handle.
    public func armSegment(_ handle: GizmoHandle) -> (start: SIMD3<Double>, end: SIMD3<Double>)? {
        switch handle {
        case .moveAxis(let axis):
            let start = halfExtent[axis.rawValue] + armLength * 0.15
            return (center + axis.unit * start, center + axis.unit * (start + armLength))
        case .scaleAxis(let axis):
            let dir = direction(of: axis, for: handle)
            let start = localHalfExtent[axis.rawValue] + armLength * 0.15
            return (center + dir * start, center + dir * (start + armLength * 0.8))
        default:
            return nil
        }
    }

    /// The uniform-scale handle: a knob off the object's front-right-top corner.
    public var uniformHandlePosition: SIMD3<Double> {
        let corner = SIMD3(halfExtent.x, -halfExtent.y, halfExtent.z)
        return center + corner + simd_normalize(SIMD3<Double>(1, -1, 1)) * armLength * 0.3
    }

    /// Ring radius for an axis: around the object, never smaller than the arm length.
    public func ringRadius(_ axis: Axis) -> Double {
        let e = halfExtent
        let inPlane: Double = switch axis {
        case .x: simd_length(SIMD2(e.y, e.z))
        case .y: simd_length(SIMD2(e.x, e.z))
        case .z: simd_length(SIMD2(e.x, e.y))
        }
        return max(armLength * 0.9, inPlane + armLength * 0.2)
    }

    public static func handles(for mode: GizmoMode) -> [GizmoHandle] {
        switch mode {
        case .move: [.moveAxis(.x), .moveAxis(.y)]
        case .rotate: [.ring(.z), .ring(.x), .ring(.y)]
        case .scale: [.scaleUniform, .scaleAxis(.x), .scaleAxis(.y), .scaleAxis(.z)]
        }
    }

    /// The direction of a handle's arm in the world.
    public func direction(of axis: Axis, for handle: GizmoHandle) -> SIMD3<Double> {
        if case .scaleAxis = handle { return simd_act(objectRotation, axis.unit) }
        return axis.unit
    }

    /// Points along a rotation ring, world space.
    public func ringPoints(_ axis: Axis, count: Int = 64) -> [SIMD3<Double>] {
        let a = axis.unit
        let u = simd_normalize(simd_cross(a, abs(a.z) < 0.9 ? [0, 0, 1] : [1, 0, 0]))
        let v = simd_cross(a, u)
        let r = ringRadius(axis)
        return (0..<count).map { i in
            let t = Double(i) / Double(count) * 2 * .pi
            return center + (u * cos(t) + v * sin(t)) * r
        }
    }

    /// The handle under a screen point, if any (nearest wins).
    public func hitTest(_ point: CGPoint, mode: GizmoMode, camera: ViewportCamera, viewport: CGSize) -> GizmoHandle? {
        hitTestWithDistance(point, mode: mode, camera: camera, viewport: viewport)?.handle
    }

    /// Points from a handle's drawn shape within which it wins even over the object under it.
    public static let exactRadius = 8.0

    /// The nearest handle within the hit radius, how far (points) the touch is from it, and
    /// how deep (mm from the eye) the nearest part of it is, so a handle behind the object
    /// doesn't steal a touch on the object.
    public func hitTestWithDistance(_ point: CGPoint, mode: GizmoMode, camera: ViewportCamera,
                                    viewport: CGSize) -> (handle: GizmoHandle, distance: Double, depth: Double)? {
        func screen(_ p: SIMD3<Double>) -> (SIMD2<Double>, Double)? {
            camera.project(SIMD3<Float>(p), in: viewport).map { (SIMD2(Double($0.point.x), Double($0.point.y)), Double($0.depth)) }
        }
        let p = SIMD2(Double(point.x), Double(point.y))
        var best: (handle: GizmoHandle, distance: Double, depth: Double)?
        func consider(_ h: GizmoHandle, _ d: Double, _ depth: Double) {
            if d <= Self.hitRadius, d < (best?.distance ?? .infinity) { best = (h, d, depth) }
        }
        for handle in Self.handles(for: mode) {
            switch handle {
            case .moveAxis, .scaleAxis:
                guard let seg = armSegment(handle), let a = screen(seg.start), let b = screen(seg.end) else { continue }
                let t = Self.parameter(p, a.0, b.0)
                consider(handle, simd_distance(p, a.0 + (b.0 - a.0) * t), a.1 + (b.1 - a.1) * t)
            case .ring(let axis):
                let pts = ringPoints(axis).compactMap(screen)
                guard pts.count > 2 else { continue }
                var d = Double.infinity, depth = 0.0
                for i in 0..<pts.count {
                    let a = pts[i], b = pts[(i + 1) % pts.count]
                    let t = Self.parameter(p, a.0, b.0)
                    let di = simd_distance(p, a.0 + (b.0 - a.0) * t)
                    if di < d { d = di; depth = a.1 + (b.1 - a.1) * t }
                }
                consider(handle, d, depth)
            case .scaleUniform:
                guard let c = screen(uniformHandlePosition) else { continue }
                consider(handle, simd_distance(p, c.0), c.1)
            case .body:
                break
            }
        }
        return best
    }

    /// Where along ab (0…1) the point closest to p is.
    static func parameter(_ p: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double {
        let ab = b - a
        let len2 = simd_length_squared(ab)
        guard len2 > 1e-9 else { return 0 }
        return max(0, min(1, simd_dot(p - a, ab) / len2))
    }

    /// Distance from p to the segment ab, in points.
    static func distance(_ p: SIMD2<Double>, _ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double {
        let ab = b - a
        let len2 = simd_length_squared(ab)
        guard len2 > 1e-9 else { return simd_distance(p, a) }
        let t = max(0, min(1, simd_dot(p - a, ab) / len2))
        return simd_distance(p, a + ab * t)
    }
}

/// One drag of a handle: the transform at the start, and how far the drag has gone.
/// Values are relative to the start, so snapping counts whole steps from where you began.
public struct GizmoDrag: Sendable {
    public let handle: GizmoHandle
    public let start: ObjectTransform
    let layout: GizmoLayout
    let startPoint: CGPoint
    /// Body drags: where the finger met the object, and the bed-parallel plane through it.
    let grab: SIMD3<Double>?
    let startAxisParameter: Double?
    var lastAngle: Double = 0
    var accumulatedAngle: Double = 0

    /// A short description of the current change ("+12.0 mm", "45°", "120 %"), for the
    /// readout beside the finger and for VoiceOver.
    public private(set) var readout = ""

    public init(handle: GizmoHandle, object: PlateObject, layout: GizmoLayout, at point: CGPoint,
                grab: SIMD3<Double>? = nil, camera: ViewportCamera, viewport: CGSize) {
        self.handle = handle
        start = object.transform
        self.layout = layout
        startPoint = point
        self.grab = grab
        let ray = camera.ray(through: point, in: viewport)
        switch handle {
        case .moveAxis(let a), .scaleAxis(let a):
            startAxisParameter = Self.axisParameter(ray, origin: layout.center, axis: layout.direction(of: a, for: handle))
        default:
            startAxisParameter = nil
        }
        if case .ring = handle { lastAngle = Self.screenAngle(point, layout.center, camera, viewport) ?? 0 }
    }

    /// The transform for the finger at `point`. Objects are dropped to the bed by the editor.
    public mutating func update(to point: CGPoint, camera: ViewportCamera, viewport: CGSize, snapping: Snapping) -> ObjectTransform {
        var t = start
        let ray = camera.ray(through: point, in: viewport)
        switch handle {
        case .body:
            guard let grab, let hit = Self.intersectPlane(ray, point: grab, normal: [0, 0, 1]) else { return t }
            let d = hit - grab
            let dx = snapping.snapMove(d.x), dy = snapping.snapMove(d.y)
            t.position += SIMD3(dx, dy, 0)
            readout = String(format: "X %+.1f  Y %+.1f mm", dx, dy)
        case .moveAxis(let axis):
            let dir = axis.unit
            guard let s0 = startAxisParameter, let s = Self.axisParameter(ray, origin: layout.center, axis: dir) else { return t }
            let d = snapping.snapMove(s - s0)
            t.position += dir * d
            readout = String(format: "%@ %+.1f mm", axis.name, d)
        case .ring(let axis):
            guard let a = Self.screenAngle(point, layout.center, camera, viewport) else { return t }
            var delta = a - lastAngle
            if delta > .pi { delta -= 2 * .pi }
            if delta < -.pi { delta += 2 * .pi }
            accumulatedAngle += delta
            lastAngle = a
            // Counter-clockwise on screen is a positive turn when the axis points at the eye.
            let facing = simd_dot(axis.unit, SIMD3<Double>(camera.position) - layout.center) >= 0 ? 1.0 : -1.0
            let degrees = snapping.snapAngle(degrees: accumulatedAngle * facing * 180 / .pi)
            t.rotation = (simd_quatd(angle: degrees * .pi / 180, axis: axis.unit) * start.rotation).normalized
            readout = String(format: "%@ %+.0f°", axis.name, degrees)
        case .scaleAxis(let axis):
            let dir = layout.direction(of: axis, for: handle)
            guard let s0 = startAxisParameter, abs(s0) > 1e-6,
                  let s = Self.axisParameter(ray, origin: layout.center, axis: dir) else { return t }
            let f = snapping.snapScale(max(0.01, s / s0))
            t.scale[axis.rawValue] = start.scale[axis.rawValue] * f
            readout = String(format: "%@ %.0f %%", axis.name, f * 100)
        case .scaleUniform:
            guard let c = camera.project(SIMD3<Float>(layout.center), in: viewport)?.point else { return t }
            let d0 = hypot(startPoint.x - c.x, startPoint.y - c.y)
            let d1 = hypot(point.x - c.x, point.y - c.y)
            let f: Double = d0 > 3 ? Double(d1 / d0) : 1
            let snapped = snapping.snapScale(max(0.01, f))
            t.scale = start.scale * snapped
            readout = String(format: "%.0f %%", snapped * 100)
        }
        return t
    }

    /// Where along an axis line (through `origin`) the ray passes closest; nil when the axis
    /// points almost straight at the eye.
    static func axisParameter(_ ray: ViewportRay, origin: SIMD3<Double>, axis: SIMD3<Double>) -> Double? {
        let direction = SIMD3<Double>(ray.direction)
        let b = simd_dot(axis, direction)
        let denom = 1 - b * b
        guard denom > 1e-4 else { return nil }
        let w0 = origin - SIMD3<Double>(ray.origin)
        let d = simd_dot(axis, w0), e = simd_dot(direction, w0)
        return (b * e - d) / denom
    }

    /// Where the ray meets the plane through `point` with normal `normal`, if it does (ahead).
    static func intersectPlane(_ ray: ViewportRay, point: SIMD3<Double>, normal: SIMD3<Double>) -> SIMD3<Double>? {
        let origin = SIMD3<Double>(ray.origin), direction = SIMD3<Double>(ray.direction)
        let denom = simd_dot(normal, direction)
        guard abs(denom) > 1e-9 else { return nil }
        let t = simd_dot(normal, point - origin) / denom
        return t > 0 ? origin + direction * t : nil
    }

    /// Angle of a screen point around the projected center, counter-clockwise, y up.
    static func screenAngle(_ p: CGPoint, _ center: SIMD3<Double>, _ camera: ViewportCamera, _ viewport: CGSize) -> Double? {
        guard let c = camera.project(SIMD3<Float>(center), in: viewport)?.point else { return nil }
        let dx = Double(p.x - c.x), dy = Double(c.y - p.y)
        guard dx * dx + dy * dy > 4 else { return nil }
        return atan2(dy, dx)
    }
}
