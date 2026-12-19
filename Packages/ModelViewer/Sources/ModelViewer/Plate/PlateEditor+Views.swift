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
