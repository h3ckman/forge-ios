// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The words Camera Control shows over the camera, from the app's String Catalog (this package
/// reports values, the app owns the words). The app sets them once at launch; these defaults
/// are only for tests and previews.
@MainActor
public enum CameraControlWords {
    /// The lens picker's title.
    public static var lens = "Lens"
    /// The ultra-wide close up, first in the lens picker.
    public static var macro = "Macro"
}

/// The titles Camera Control's lens picker shows.
public enum CameraControlLens {
    /// "1×", "2×", "0.5×": the zoom factor as the Camera app writes it.
    public static func zoomTitle(_ factor: Double, locale: Locale = .current) -> String {
        factor.formatted(.number.precision(.fractionLength(0...1)).locale(locale)) + "×"
    }

    /// A lens's title: the app's word for Macro, else its zoom factor.
    @MainActor
    public static func title(isMacro: Bool, factor: Double, locale: Locale = .current) -> String {
        isMacro ? CameraControlWords.macro : zoomTitle(factor, locale: locale)
    }
}

#if os(iOS)
import AVFoundation

/// Camera Control's slides on the AVFoundation engine (docs/plans/create-camera.md, E5): a lens
/// picker (*Macro · 1× · 2× · 5×*) and the system zoom slider. The picker drives the same lens
/// state as the on-screen choice: turning it calls `onIndex`, and a change from either side
/// comes back through `update(lensTitles:selected:)`. ARKit's session has no controls; there, only the click works.
final class CaptureControls: NSObject, AVCaptureSessionControlsDelegate, @unchecked Sendable {
    /// The lenses' titles and the chosen one, as the main actor last set them; `install` reads
    /// them on the session's queue.
    private struct Lenses { var titles: [String] = []; var selected = 0; var pickerTitle = "" }

    /// The person turned the picker to the lens at this index.
    private let onIndex: @MainActor (Int) -> Void
    /// Where the controls' actions run; the picker's `selectedIndex` is only set here.
    private let actionQueue = DispatchQueue(label: "CaptureKit.controls")
    private let lock = NSLock()
    private var lenses = Lenses()
    /// The picker and its lens count; read and written on `actionQueue`.
    private var picker: (control: AVCaptureIndexPicker, count: Int)?

    init(onIndex: @escaping @MainActor (Int) -> Void) {
        self.onIndex = onIndex
    }

    /// The lenses the engine offers and the one in use, from the main actor: when the list is
    /// found and whenever the lens changes (from the picker or on screen). Moves the picker to
    /// match without calling `onIndex` back. A new list takes effect at the next `install`.
    @MainActor
    func update(lensTitles: [String], selected: Int) {
        let pickerTitle = CameraControlWords.lens
        lock.withLock { lenses = Lenses(titles: lensTitles, selected: selected, pickerTitle: pickerTitle) }
        actionQueue.async { [weak self] in
            guard let picker = self?.picker, (0..<picker.count).contains(selected),
                  picker.control.selectedIndex != selected else { return }
            picker.control.selectedIndex = selected
        }
    }

    /// Adds the lens picker (with more than one lens) and the zoom slider for `device` to
    /// `session`, replacing any added before: the device can change with the lens. Call on the
    /// session's queue, between `beginConfiguration` and `commitConfiguration`, each time the
    /// device is chosen (`PhotoCamera.configureControls`). Does nothing without Camera Control.
    /// - Returns: whether any control was added.
    @discardableResult
    func install(on session: AVCaptureSession, device: AVCaptureDevice, symbolName: String = "camera.aperture") -> Bool {
        guard session.supportsControls else { return false }
        session.controls.forEach { session.removeControl($0) }
        session.setControlsDelegate(self, queue: actionQueue)

        let lenses = lock.withLock { self.lenses }
        var added: [AVCaptureControl] = []
        var newPicker: (AVCaptureIndexPicker, Int)?
        if lenses.titles.count > 1 {
            let picker = AVCaptureIndexPicker(lenses.pickerTitle, symbolName: symbolName, localizedIndexTitles: lenses.titles)
            picker.selectedIndex = min(max(lenses.selected, 0), lenses.titles.count - 1)
            let onIndex = self.onIndex
            picker.setActionQueue(actionQueue) { index in
                Task { @MainActor in onIndex(index) }
            }
            added.append(picker)
            newPicker = (picker, lenses.titles.count)
        }
        actionQueue.sync { picker = newPicker.map { (control: $0.0, count: $0.1) } }
        // The system's own zoom slider: it zooms the device itself and shows the Camera app's marks.
        added.append(AVCaptureSystemZoomSlider(device: device))

        for control in added.prefix(session.maxControlsCount) where session.canAddControl(control) {
            session.addControl(control)
        }
        return !session.controls.isEmpty
    }

    // MARK: AVCaptureSessionControlsDelegate

    // Nothing on the page changes while the controls are up: the overlay is the system's.
    func sessionControlsDidBecomeActive(_ session: AVCaptureSession) {}
    func sessionControlsWillEnterFullscreenAppearance(_ session: AVCaptureSession) {}
    func sessionControlsWillExitFullscreenAppearance(_ session: AVCaptureSession) {}
    func sessionControlsDidBecomeInactive(_ session: AVCaptureSession) {}
}
#endif
