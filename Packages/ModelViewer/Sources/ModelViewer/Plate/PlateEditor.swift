// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import simd

/// The state behind a plate canvas: the plate, the selection, the gizmo, the camera, and
/// undo. One per Workspace window, owned by the Workspace's model; the canvas, the object
/// list, and the inspector all read and change this one object, so changing the layout (an
/// iPad window resized) never loses the selection, the camera, or an edit in progress.
@MainActor
@Observable
public final class PlateEditor {
    public private(set) var plate: Plate
    public var selection: UUID? {
        didSet { if selection != oldValue { layFlatPreview = nil; changed() } }
    }
    public var mode: GizmoMode = .move { didSet { changed() } }
    public var snapping = Snapping()
    /// While on, a tap picks a face to lay the selected object on (two taps: preview, then apply).
    public var isPickingFace = false {
        didSet { if !isPickingFace { layFlatPreview = nil }; changed() }
    }
    /// The face a first tap picked, shown highlighted until a second tap or "Lay flat" applies it.
    public private(set) var layFlatPreview: PlateHit?
    /// Not observed: a camera step redraws only the 3D view (through `onCameraChange`), never
    /// SwiftUI or the objects (forge-ios#58).
    @ObservationIgnored public var camera: OrbitCamera { didSet { onCameraChange?() } }
    /// Called after every camera or viewport change; the canvas moves its camera and gizmo.
    @ObservationIgnored package var onCameraChange: (@MainActor () -> Void)?
    /// Whether the camera is still at the home view (then it refits when the canvas resizes).
    public private(set) var cameraIsHome = true
    public private(set) var history = PlateHistory()
    /// The readout of the drag in progress ("X +12.0 mm"), nil when nothing is being dragged.
    public private(set) var dragReadout: String?
    /// The handle being dragged, for highlighting.
    public private(set) var activeHandle: GizmoHandle?
    /// Bumped on every change that affects drawing; the canvas watches it.
    public private(set) var revision = 0
    /// Bumped only when the plate itself changes (what a slice depends on).
    public private(set) var plateRevision = 0
    public var viewport = CGSize(width: 400, height: 400) {
        didSet {
            guard viewport != oldValue else { return }
            if cameraIsHome { camera = homeCamera } else { onCameraChange?() }
        }
    }
    /// Points at the bottom of the canvas covered by other UI (the inspector sheet on a phone);
    /// the home view keeps the plate above it.
    public var obscuredBottom: CGFloat = 0 {
        didSet { if obscuredBottom != oldValue, cameraIsHome { camera = homeCamera } }
    }

    private var drag: Interaction?

    private enum Interaction {
        case gizmo(GizmoDrag, objectID: UUID, before: Plate, fine: Bool)
        case orbit(last: CGPoint)
    }

    public init(plate: Plate = Plate()) {
        self.plate = plate
        camera = OrbitCamera.home(volumeMin: plate.machine.volume.min, volumeMax: plate.machine.volume.max)
        camera = homeCamera
    }

    // MARK: Reading

    public var selectedObject: PlateObject? { selection.flatMap { plate[$0] } }
    public func fit(of id: UUID) -> Fit { plate[id].map { plate.fit(of: $0) } ?? .fits }
    /// The first object outside the build volume, if any.
    public var fitProblem: UUID? { plate.objects.first { !plate.fit(of: $0).fits }?.id }
    public var canUndo: Bool { history.canUndo }
    public var canRedo: Bool { history.canRedo }
    public var isDragging: Bool { if case .gizmo = drag { true } else { false } }

    // MARK: Commands (each one undo step)

    /// Applies a change as one undo step named `name`.
    public func perform(_ name: String, _ change: (inout Plate) -> Void) {
        let before = plate
        change(&plate)
        history.record(before, selection: selection, name: name)
        plateChanged()
    }

    @discardableResult
    public func add(_ imported: [ImportedObject]) -> [UUID] {
        var ids: [UUID] = []
        perform(imported.count == 1 ? "Add \(imported[0].name)" : "Add Models") { plate in
            for o in imported { ids.append(plate.add(o)) }
        }
        selection = ids.last
        return ids
    }

    public func remove(_ id: UUID) {
        perform("Delete") { $0[id] = nil }
        if selection == id { selection = nil }
    }

    public func duplicate(_ id: UUID) {
        var copy: UUID?
        perform("Duplicate") { copy = $0.duplicate(id) }
        selection = copy ?? selection
    }

    public func center(_ id: UUID) { perform("Center") { $0.center(id) } }
    public func dropToBed(_ id: UUID) { perform("Drop to Bed") { $0.dropToBed(id) } }
    public func arrange() { perform("Arrange") { $0.arrange() } }
    public func autoLayFlat(_ id: UUID) { perform("Lay Flat") { $0.autoLayFlat(id) } }

    /// Turns an object about a world axis through its center (VoiceOver, menu commands).
    public func rotate(_ id: UUID, degrees: Double, about axis: Axis) {
        perform("Rotate") { plate in
            guard var o = plate[id] else { return }
            o.transform.rotation = (simd_quatd(angle: degrees * .pi / 180, axis: axis.unit) * o.transform.rotation).normalized
            plate[id] = o
            plate.dropToBed(id)
        }
    }

    public func rename(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, plate[id]?.name != trimmed else { return }
        perform("Rename") { $0[id]?.name = trimmed }
    }

    /// Sets a transform from the inspector's numbers (no snapping), keeping the object on the bed.
    public func setTransform(_ id: UUID, _ transform: ObjectTransform, name: String = "Change") {
        perform(name) { plate in
            plate[id]?.transform = transform
            plate.dropToBed(id)
        }
    }

    /// Sets the object's size in mm along its own axes (the inspector's Size fields).
    public func setSize(_ id: UUID, _ size: SIMD3<Double>, uniform: Bool) {
        guard let o = plate[id] else { return }
        let base = o.mesh.bounds.size
        var t = o.transform
        var s = SIMD3<Double>(
            base.x > 0 ? size.x / base.x : t.scale.x,
            base.y > 0 ? size.y / base.y : t.scale.y,
            base.z > 0 ? size.z / base.z : t.scale.z)
        if uniform {
            // Keep proportions from whichever axis changed.
            let ratios = s / t.scale
            let changed = (0..<3).max { abs(ratios[$0] - 1) < abs(ratios[$1] - 1) } ?? 0
            s = t.scale * ratios[changed]
        }
        t.scale = simd_max(s, SIMD3(repeating: 0.001))
        setTransform(id, t, name: "Scale")
    }

    /// Arrow keys: nudge the selection across the bed.
    public func nudge(dx: Double, dy: Double) {
        guard let id = selection else { return }
        perform("Move") { plate in
            plate[id]?.transform.position += SIMD3(dx, dy, 0)
        }
    }

    public func undo() {
        guard let step = history.undo(current: plate, selection: selection) else { return }
        plate = step.plate
        selection = step.selection.flatMap { plate[$0] != nil ? $0 : nil }
        plateChanged()
    }

    public func redo() {
        guard let step = history.redo(current: plate, selection: selection) else { return }
        plate = step.plate
        selection = step.selection.flatMap { plate[$0] != nil ? $0 : nil }
        plateChanged()
    }

    // MARK: Camera

    public func resetCamera() {
        camera = homeCamera
        cameraIsHome = true
    }

    /// The home view fitted to the visible part of the canvas.
    public var homeCamera: OrbitCamera {
        let visible = max(1, viewport.height - obscuredBottom)
        let aspect = Double(viewport.width / visible)
        var home = OrbitCamera.home(volumeMin: plate.machine.volume.min, volumeMax: plate.machine.volume.max, aspect: aspect)
        // Fitted for the visible height; the full viewport is taller, so widen the distance by
        // the ratio, then lift the plate above the covered part.
        home.distance *= Double(viewport.height / visible)
        home.maxDistance = home.distance * 4
        if obscuredBottom > 0 {
            home.pan(dx: 0, dy: -Double(obscuredBottom) / 2, viewportHeight: Double(viewport.height))
        }
        return home
    }

    /// Back to the home view, animated over 0.3 s unless Reduce Motion is on.
    public func goHome(animated: Bool = true) {
        let target = homeCamera
        guard animated else { resetCamera(); return }
        CameraAnimation.run(from: camera, to: target, apply: { [weak self] in self?.camera = $0 },
                            done: { [weak self] in self?.cameraIsHome = true })
    }

    public func orbit(dx: Double, dy: Double) { leaveHome(); camera.orbit(dx: dx, dy: dy) }
    public func orbit(yaw: Double, pitch: Double) { leaveHome(); camera.orbit(yaw: yaw, pitch: pitch) }
    public func pan(dx: Double, dy: Double) { leaveHome(); camera.pan(dx: dx, dy: dy, viewportHeight: Double(viewport.height)) }
    public func zoom(by factor: Double) { leaveHome(); camera.zoom(by: factor) }

    /// Writes `cameraIsHome` only when it changes: every write notifies its observers.
    private func leaveHome() { if cameraIsHome { cameraIsHome = false } }

    // MARK: Canvas input (points in the canvas, origin top-left)

    /// What a one-finger (or Pencil, or primary-button) drag starting here will do.
    public enum DragTarget: Equatable, Sendable {
        case handle(GizmoHandle)
        case object(UUID)
        case camera
    }

    /// Decides what a drag starting at `point` grabs. A handle of the selected object first;
    /// then the selected object itself (moves it across the bed); with `pickUp` (a long press,
    /// or the Pencil) any object, which it selects. Otherwise the drag orbits the camera.
    ///
    /// Handles get 44-point targets, but on a small object those would cover it, so: a touch
    /// right on a handle's drawn shape grabs the handle if that part of it is in front of the
    /// object under the finger; a touch on the object grabs the object; otherwise the nearest
    /// handle within reach.
    public func dragTarget(at point: CGPoint, pickUp: Bool = false) -> DragTarget {
        var handle: (handle: GizmoHandle, distance: Double, depth: Double)?
        if let o = selectedObject, let layout = GizmoLayout(object: o, camera: camera, viewport: viewport) {
            handle = layout.hitTestWithDistance(point, mode: mode, camera: camera, viewport: viewport)
        }
        let ray = camera.ray(through: point, viewport: viewport)
        let hit = plate.hit(ray)
        let hitDepth = hit.map { simd_dot($0.point - camera.eye, camera.forward) } ?? .infinity
        if let handle, handle.distance <= GizmoLayout.exactRadius, handle.depth < hitDepth {
            return .handle(handle.handle)
        }
        if let hit, hit.objectID == selection || pickUp {
            return .object(hit.objectID)
        }
        if let handle { return .handle(handle.handle) }
        return .camera
    }

    /// Starts a drag. `fine` (Pencil) uses finer snapping; `snap == false` (⇧ held) turns it off.
    public func beginDrag(at point: CGPoint, pickUp: Bool = false, fine: Bool = false) {
        dragReadout = nil
        switch dragTarget(at: point, pickUp: pickUp) {
        case .handle(let h):
            guard let o = selectedObject, let layout = GizmoLayout(object: o, camera: camera, viewport: viewport) else { return }
            let d = GizmoDrag(handle: h, object: o, layout: layout, at: point, camera: camera, viewport: viewport)
            drag = .gizmo(d, objectID: o.id, before: plate, fine: fine)
            activeHandle = h
        case .object(let id):
            let ray = camera.ray(through: point, viewport: viewport)
            guard let hit = plate.hit(ray), let o = plate[id] else { return }
            selection = id
            guard let layout = GizmoLayout(object: o, camera: camera, viewport: viewport) else { return }
            let d = GizmoDrag(handle: .body, object: o, layout: layout, at: point, grab: hit.point, camera: camera, viewport: viewport)
            drag = .gizmo(d, objectID: id, before: plate, fine: fine)
            activeHandle = .body
        case .camera:
            drag = .orbit(last: point)
        }
        changed()
    }

    public func continueDrag(to point: CGPoint, snap: Bool = true) {
        switch drag {
        case .gizmo(var d, let id, let before, let fine):
            var s = fine ? Snapping.fine : snapping
            if !snap { s.isEnabled = false }
            let t = d.update(to: point, camera: camera, viewport: viewport, snapping: s)
            plate[id]?.transform = t
            if case .moveAxis = d.handle {} else if case .body = d.handle {} else { plate.dropToBed(id) }
            dragReadout = d.readout
            drag = .gizmo(d, objectID: id, before: before, fine: fine)
            plateRevision += 1
            changed()
        case .orbit(let last):
            orbit(dx: Double(point.x - last.x), dy: Double(point.y - last.y))
            drag = .orbit(last: point)
        case nil:
            break
        }
    }

    public func endDrag() {
        if case .gizmo(let d, let id, let before, _) = drag {
            plate.dropToBed(id)
            let name = switch d.handle {
            case .body, .moveAxis: "Move"
            case .ring: "Rotate"
            case .scaleAxis, .scaleUniform: "Scale"
            }
            if plate[id]?.transform != before[id]?.transform {
                history.record(before, selection: selection, name: name)
            }
            plateChanged()
        }
        drag = nil
        dragReadout = nil
        activeHandle = nil
        changed()
    }

    public func cancelDrag() {
        if case .gizmo(_, _, let before, _) = drag { plate = before; plateChanged() }
        drag = nil
        dragReadout = nil
        activeHandle = nil
        changed()
    }

    /// A tap: picks a face while picking faces, otherwise selects what's under it (or nothing).
    public func tap(at point: CGPoint) {
        let hit = plate.hit(camera.ray(through: point, viewport: viewport))
        if isPickingFace {
            guard let hit, hit.objectID == selection else { isPickingFace = false; return }
            if let preview = layFlatPreview, preview.objectID == hit.objectID,
               simd_dot(preview.normal, hit.normal) > 0.999 {
                applyLayFlatPreview()
            } else {
                layFlatPreview = hit
                changed()
            }
            return
        }
        selection = hit?.objectID
    }

    /// Lays the selected object on the previewed face.
    public func applyLayFlatPreview() {
        guard let preview = layFlatPreview else { return }
        perform("Lay on Face") { $0.layFlat(preview.objectID, worldNormal: preview.normal) }
        isPickingFace = false
    }

    // MARK: Change tracking

    private func plateChanged() {
        plateRevision += 1
        if let s = selection, plate[s] == nil { selection = nil }
        changed()
    }

    private func changed() { revision &+= 1 }
}

extension PlateEditor: CameraControlling {}
