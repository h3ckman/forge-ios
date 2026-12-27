// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import Sampo3D
import simd
import SwiftUI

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
    /// Counts the Pencil's mode changes (a double tap or squeeze), for the canvas's haptic.
    public private(set) var pencilModeChanges = 0
    public var snapping = Snapping()
    /// While on, a tap picks a face to lay the selected object on (two taps: preview, then apply).
    public var isPickingFace = false {
        didSet { if !isPickingFace { layFlatPreview = nil }; changed() }
    }
    /// The face a first tap picked, shown highlighted until a second tap or "Lay flat" applies it.
    public private(set) var layFlatPreview: PlateHit?
    /// The camera, `nil` at the home view, which refits as the canvas changes size. It's the
    /// binding Sampo3D's `ViewportView` moves: gestures write it, and commands set it (animated
    /// inside `withAnimation`). Only the viewport's gesture layer reads it, so a gesture step
    /// redraws the 3D view and never the rest of the canvas (forge-ios#58).
    public var camera: ViewportCamera? {
        didSet {
            displayedCamera = camera ?? homeCamera
            if (camera == nil) != cameraIsHome { cameraIsHome = camera == nil }
        }
    }
    /// The camera on screen, animation and coasting frames included: what taps, drags, the
    /// gizmo's size and the View menu's moves start from. The renderer sets it with every frame
    /// it draws; not observed, so a frame never redraws SwiftUI.
    @ObservationIgnored public private(set) var displayedCamera: ViewportCamera
    /// Whether the camera is at the home view. Written only when it changes, so views that
    /// watch it aren't redrawn by every gesture step.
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
    /// The canvas's size in points.
    public var viewport = CGSize(width: 400, height: 400) {
        didSet { if viewport != oldValue, cameraIsHome { displayedCamera = homeCamera } }
    }
    /// Points at the bottom of the canvas covered by other UI (the inspector sheet on a phone);
    /// the home view keeps the plate above it.
    public var obscuredBottom: CGFloat = 0 {
        didSet { if obscuredBottom != oldValue, cameraIsHome { displayedCamera = homeCamera } }
    }

    /// The gizmo drag in progress.
    private var drag: (gizmo: GizmoDrag, objectID: UUID, before: Plate, fine: Bool)?

    public init(plate: Plate = Plate()) {
        self.plate = plate
        displayedCamera = ViewportCamera(target: .zero, distance: 100)
        displayedCamera = homeCamera
    }

    // MARK: Reading

    public var selectedObject: PlateObject? { selection.flatMap { plate[$0] } }
    public func fit(of id: UUID) -> Fit { plate[id].map { plate.fit(of: $0) } ?? .fits }
    /// The first object outside the build volume, if any.
    public var fitProblem: UUID? { plate.objects.first { !plate.fit(of: $0).fits }?.id }
    public var canUndo: Bool { history.canUndo }
    public var canRedo: Bool { history.canRedo }
    public var isDragging: Bool { drag != nil }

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

    /// Moves the plate to another printer's bed (`Plate.move(to:)`), its undo steps too, so undoing
    /// an edit never brings the old bed back. Not an edit: there's nothing to undo, and
    /// `plateRevision` stays, since every object is where it was from the bed's middle.
    public func setMachine(_ machine: MachineDefinition) {
        guard machine != plate.machine else { return }
        endDrag()
        plate.move(to: machine)
        history.move(to: machine)
        if cameraIsHome { displayedCamera = homeCamera }
        changed()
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

    /// What the home view frames: the build volume.
    public var homeBounds: ViewportBounds {
        plate.machine.volume.viewportBounds
    }

    /// Where the home view looks: the bed's center, a quarter of the way up the volume.
    public var homeFocus: SIMD3<Float> {
        let b = homeBounds
        return SIMD3(b.center.x, b.center.y, b.min.z + b.size.z * 0.25)
    }

    /// The home view fitted to the part of the canvas above `obscuredBottom`, as Sampo3D's
    /// viewport computes it.
    public var homeCamera: ViewportCamera {
        ViewportCamera.home(fitting: homeBounds, focus: homeFocus, in: viewport, obscured: obscured)
    }

    /// The canvas's covered edges, for Sampo3D.
    public var obscured: ViewportInsets { ViewportInsets(bottom: obscuredBottom) }

    /// Back to the home view, animated over 0.3 s unless Reduce Motion is on.
    public func goHome(animated: Bool = true) { setCamera(nil, animated: animated) }

    /// Zooms toward the target by whole 1.15× steps (positive: closer), within the home view's
    /// limits, as Sampo3D's ⌘+ and ⌘− do.
    public func zoom(steps: Float) {
        var zoomed = displayedCamera
        zoomed.zoom(by: pow(ViewportCamera.zoomStep, steps), limits: ViewportCamera.distanceLimits(home: homeCamera.distance))
        setCamera(zoomed, animated: false)
    }

    /// Sets the camera; animated, the viewport moves to it over 0.3 s (Sampo3D jumps under
    /// Reduce Motion).
    func setCamera(_ target: ViewportCamera?, animated: Bool) {
        if animated { withAnimation { camera = target } } else { camera = target }
    }

    /// The renderer drew `camera`: taps and drags pick with it, and the gizmo keeps its size.
    package func cameraDidDisplay(_ camera: ViewportCamera) { displayedCamera = camera }

    // MARK: Canvas input (points in the canvas, origin top-left; `ViewportManipulating`)

    /// Plain arrow keys nudge the selection 1 mm across the bed; Sampo3D's viewport orbits with
    /// them otherwise, and with ⌥ always.
    public func keyPressed(_ press: ViewportInput.KeyPress) -> Bool {
        guard selection != nil, press.modifiers.isEmpty else { return false }
        switch press.key {
        case .leftArrow: nudge(dx: -1, dy: 0)
        case .rightArrow: nudge(dx: 1, dy: 0)
        case .upArrow: nudge(dx: 0, dy: 1)
        case .downArrow: nudge(dx: 0, dy: -1)
        default: return false
        }
        return true
    }

    /// A tap: picks a face while picking faces, otherwise selects what's under it (or nothing).
    public func tap(at point: CGPoint) {
        let hit = plate.hit(displayedCamera.ray(through: point, in: viewport))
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

// MARK: - Drags and taps from Sampo3D's viewport

/// Sampo3D's `ViewportInput` decides what a drag grabs (forge-ios docs/features/plate.md,
/// "Input"), from what `hitTest` reports: the gizmo's handles of the selected object and the
/// objects under a point. Camera drags never reach the editor.
extension PlateEditor: ViewportManipulating {
    public typealias Handle = GizmoHandle
    public typealias Object = UUID

    /// Handles get 44-point targets, but on a small object those would cover it, so a handle
    /// counts as touched on its drawn shape only within `GizmoLayout.exactRadius`.
    public func hitTest(_ point: CGPoint, camera: ViewportCamera, in size: CGSize) -> ViewportHit<GizmoHandle, UUID> {
        var result = ViewportHit<GizmoHandle, UUID>()
        if let o = selectedObject, let layout = GizmoLayout(object: o, camera: camera, viewport: size),
           let handle = layout.hitTestWithDistance(point, mode: mode, camera: camera, viewport: size) {
            result.handle = .init(handle.handle, isOnShape: handle.distance <= GizmoLayout.exactRadius, depth: Float(handle.depth))
        }
        if let hit = plate.hit(camera.ray(through: point, in: size)) {
            result.object = .init(hit.objectID, isSelected: hit.objectID == selection,
                                  depth: camera.depth(of: SIMD3<Float>(hit.point)))
        }
        return result
    }

    /// A double tap on an object fits it into view.
    public func bounds(of object: UUID) -> ViewportBounds? {
        plate[object]?.worldBounds.viewportBounds
    }

    /// Starts a drag; the Pencil's `.fine` precision snaps in finer steps.
    public func beginDrag(_ target: ViewportDragTarget<GizmoHandle, UUID>, at point: CGPoint, precision: ViewportDragPrecision) {
        dragReadout = nil
        let camera = displayedCamera, fine = precision == .fine
        switch target {
        case .handle(let h):
            guard let o = selectedObject, let layout = GizmoLayout(object: o, camera: camera, viewport: viewport) else { return }
            drag = (GizmoDrag(handle: h, object: o, layout: layout, at: point, camera: camera, viewport: viewport), o.id, plate, fine)
            activeHandle = h
        case .object(let id):
            guard let hit = plate.hit(camera.ray(through: point, in: viewport)), let o = plate[id] else { return }
            selection = id
            guard let layout = GizmoLayout(object: o, camera: camera, viewport: viewport) else { return }
            drag = (GizmoDrag(handle: .body, object: o, layout: layout, at: point, grab: hit.point, camera: camera, viewport: viewport),
                    id, plate, fine)
            activeHandle = .body
        case .camera:
            return
        }
        changed()
    }

    /// `snapping` is false while ⇧ is held.
    public func continueDrag(to point: CGPoint, snapping snaps: Bool) {
        guard var d = drag else { return }
        var s = d.fine ? Snapping.fine : snapping
        if !snaps { s.isEnabled = false }
        let t = d.gizmo.update(to: point, camera: displayedCamera, viewport: viewport, snapping: s)
        plate[d.objectID]?.transform = t
        if case .moveAxis = d.gizmo.handle {} else if case .body = d.gizmo.handle {} else { plate.dropToBed(d.objectID) }
        dragReadout = d.gizmo.readout
        drag = d
        plateRevision += 1
        changed()
    }

    public func endDrag() {
        if let d = drag {
            plate.dropToBed(d.objectID)
            let name = switch d.gizmo.handle {
            case .body, .moveAxis: "Move"
            case .ring: "Rotate"
            case .scaleAxis, .scaleUniform: "Scale"
            }
            if plate[d.objectID]?.transform != d.before[d.objectID]?.transform {
                history.record(d.before, selection: selection, name: name)
            }
            plateChanged()
        }
        finishDrag()
    }

    public func cancelDrag() {
        if let d = drag { plate = d.before; plateChanged() }
        finishDrag()
    }

    /// A double tap or squeeze on Apple Pencil cycles move → rotate → scale.
    public func pencilAction() {
        let all = GizmoMode.allCases
        mode = all[((all.firstIndex(of: mode) ?? 0) + 1) % all.count]
        pencilModeChanges += 1
    }

    private func finishDrag() {
        drag = nil
        dragReadout = nil
        activeHandle = nil
        changed()
    }
}
