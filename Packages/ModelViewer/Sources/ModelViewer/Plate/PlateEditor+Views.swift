// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd

/// The View menu's camera moves: framing the objects, and the standard views.
extension PlateEditor {
    /// The camera turned as it is now, framing every object with the home view's margin (the
    /// bounds' sphere fills the visible canvas less 10%), above any covered bottom; nil with
    /// nothing on the plate.
    public var objectsCamera: OrbitCamera? {
        let bounds = plate.objects.reduce(Box3.empty) { $0.union($1.worldBounds) }
        guard !bounds.isEmpty else { return nil }
        let visible = max(1, viewport.height - obscuredBottom)
        let aspect = Double(viewport.width / visible)
        var fitted = camera
        fitted.target = bounds.center
        let radius = max(simd_length(bounds.size) / 2, 1)
        let halfV = fitted.verticalFOV / 2
        let halfH = atan(tan(halfV) * max(aspect, 0.1))
        fitted.distance = radius * 1.1 / sin(min(halfV, halfH)) * Double(viewport.height / visible)
        fitted.maxDistance = max(fitted.maxDistance, fitted.distance * 4)
        if obscuredBottom > 0 {
            fitted.pan(dx: 0, dy: -Double(obscuredBottom) / 2, viewportHeight: Double(viewport.height))
        }
        return fitted
    }

    /// Frames every object on the plate; an empty plate goes home.
    public func fitObjects(animated: Bool = true) {
        guard let fitted = objectsCamera else { goHome(animated: animated); return }
        move(to: fitted, animated: animated)
    }

    /// Turns the camera to a standard view, keeping what it looks at and how far away it is.
    public func show(_ view: StandardView, animated: Bool = true) {
        var turned = camera
        turned.yaw = view.yaw
        turned.pitch = view.pitch
        move(to: turned, animated: animated)
    }

    private func move(to target: OrbitCamera, animated: Bool) {
        // An orbit by nothing leaves the home view, so a resize no longer snaps back home.
        orbit(yaw: 0, pitch: 0)
        guard animated else { camera = target; return }
        CameraAnimation.run(from: camera, to: target, apply: { [weak self] in self?.camera = $0 })
    }
}

/// An object's numbers as values a form can bind (`$editor[position: .x, of: id]`): each read
/// is the object as it stands, each write one undo step that keeps it on the bed. Lengths are
/// in millimeters divided by `millimetersPerUnit` (25.4 for inches). Writes that change nothing
/// leave the plate and its history alone.
extension PlateEditor {
    /// Where the object's center stands across the bed (X or Y).
    public subscript(position axis: Axis, of id: UUID, millimetersPerUnit unit: Double = 1) -> Double {
        get { (plate[id]?.worldBounds.center[axis.rawValue] ?? 0) / unit }
        set {
            guard axis != .z, let o = plate[id] else { return }
            let delta = newValue * unit - o.worldBounds.center[axis.rawValue]
            guard abs(delta) > 1e-6 else { return }
            var t = o.transform
            t.position[axis.rawValue] += delta
            setTransform(id, t, name: "Move")
        }
    }

    /// The object's turn about an axis, in degrees.
    public subscript(rotation axis: Axis, of id: UUID) -> Double {
        get { plate[id]?.transform.eulerDegrees[axis.rawValue] ?? 0 }
        set {
            guard let o = plate[id] else { return }
            var angles = o.transform.eulerDegrees
            guard abs(newValue - angles[axis.rawValue]) > 1e-6 else { return }
            angles[axis.rawValue] = newValue
            var t = o.transform
            t.eulerDegrees = angles
            setTransform(id, t, name: "Rotate")
        }
    }

    /// The object's size along one of its own axes; `uniform` keeps its proportions.
    public subscript(size axis: Axis, of id: UUID, uniform uniform: Bool, millimetersPerUnit unit: Double = 1) -> Double {
        get { plate[id].map { ($0.mesh.bounds.size * $0.transform.scale)[axis.rawValue] / unit } ?? 0 }
        set {
            guard let o = plate[id] else { return }
            var size = o.mesh.bounds.size * o.transform.scale
            guard abs(newValue * unit - size[axis.rawValue]) > 1e-6 else { return }
            size[axis.rawValue] = max(0.01, newValue * unit)
            setSize(id, size, uniform: uniform)
        }
    }

    /// The object's scale in percent (its X scale); `uniform` scales every axis alike.
    public subscript(scalePercent id: UUID, uniform uniform: Bool) -> Double {
        get { (plate[id]?.transform.scale.x ?? 1) * 100 }
        set {
            guard let o = plate[id] else { return }
            let f = max(0.001, newValue / 100)
            guard abs(f - o.transform.scale.x) > 1e-9 else { return }
            var t = o.transform
            t.scale = uniform ? SIMD3(repeating: f) : SIMD3(f, t.scale.y, t.scale.z)
            setTransform(id, t, name: "Scale")
        }
    }

    /// The object's name; a blank or unchanged name is ignored.
    public subscript(name id: UUID) -> String {
        get { plate[id]?.name ?? "" }
        set { rename(id, to: newValue) }
    }
}
