// SPDX-License-Identifier: MPL-2.0
import Foundation
import Observation

/// A lens in Scan's lens choice, *Macro · 1× · 2× · 5×* (docs/plans/create-camera.md, E4).
/// Its words come from the app's String Catalog; this says only what it is.
public struct PhotoLens: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable { case macro, zoom }
    public var kind: Kind
    /// The factor shown, against the main (wide) camera: 1, 2, 5 (3 on some phones). 1 for Macro.
    public var factor: Double

    public init(kind: Kind, factor: Double) {
        self.kind = kind
        self.factor = factor
    }

    public static let macro = PhotoLens(kind: .macro, factor: 1)
    public static let wide = PhotoLens(kind: .zoom, factor: 1)
    public static func zoom(_ factor: Double) -> PhotoLens { PhotoLens(kind: .zoom, factor: factor) }

    public var id: String { kind == .macro ? "macro" : "zoom-\(factor)" }
}

/// What the back cameras offer, read from `AVCaptureDevice` (`PhotoCamera`) or given by tests.
public struct PhotoLensHardware: Sendable, Hashable {
    /// The virtual camera that switches lenses by itself.
    public enum Virtual: Sendable, Hashable {
        /// Ultra-wide, wide and telephoto (`builtInTripleCamera`).
        case triple
        /// Ultra-wide and wide (`builtInDualWideCamera`).
        case dualWide
        /// Wide and telephoto, no ultra-wide (`builtInDualCamera`): no macro.
        case dual
        case none
    }

    public var virtual: Virtual
    /// `virtualDeviceSwitchOverVideoZoomFactors`: the zoom factors where the virtual camera
    /// moves to its next lens, e.g. [2, 10] on a triple camera with a 5× telephoto.
    public var switchOverZoomFactors: [Double]
    /// `maxAvailableVideoZoomFactor` of the virtual camera.
    public var maxZoomFactor: Double
    /// `builtInLiDARDepthCamera`: photos can carry LiDAR depth.
    public var hasLiDARDepthCamera: Bool

    public init(virtual: Virtual, switchOverZoomFactors: [Double] = [], maxZoomFactor: Double = 10, hasLiDARDepthCamera: Bool = false) {
        self.virtual = virtual
        self.switchOverZoomFactors = switchOverZoomFactors
        self.maxZoomFactor = maxZoomFactor
        self.hasLiDARDepthCamera = hasLiDARDepthCamera
    }

    /// A Pro iPhone: triple camera, a 5× telephoto, LiDAR.
    public static let proWithLiDAR = PhotoLensHardware(virtual: .triple, switchOverZoomFactors: [2, 10], maxZoomFactor: 30, hasLiDARDepthCamera: true)
    /// A phone with ultra-wide and wide cameras only.
    public static let dualWide = PhotoLensHardware(virtual: .dualWide, switchOverZoomFactors: [2], maxZoomFactor: 20)
    /// One wide camera (an iPad, older phones).
    public static let wideOnly = PhotoLensHardware(virtual: .none)

    public var hasUltraWide: Bool { virtual == .triple || virtual == .dualWide }

    /// The virtual camera's zoom factor that frames as the wide camera does: the ultra-wide
    /// counts as 1 on virtual cameras that have one.
    public var wideZoomFactor: Double {
        hasUltraWide ? (switchOverZoomFactors.first ?? 1) : 1
    }

    /// The lens choice, in order: Macro (with an ultra-wide), 1×, 2× (where the zoom reaches),
    /// and the telephoto's own factor (3× or 5×) where there is one.
    public var lenses: [PhotoLens] {
        var lenses: [PhotoLens] = []
        if hasUltraWide { lenses.append(.macro) }
        lenses.append(.wide)
        let maxShown = maxZoomFactor / wideZoomFactor
        if virtual != .none, maxShown >= 2 { lenses.append(.zoom(2)) }
        let teleSwitch: Double? = switch virtual {
        case .triple: switchOverZoomFactors.count > 1 ? switchOverZoomFactors[1] : nil
        case .dual: switchOverZoomFactors.first
        default: nil
        }
        if let teleSwitch {
            let factor = (teleSwitch / wideZoomFactor * 10).rounded() / 10
            if factor > 2, !lenses.contains(.zoom(factor)) { lenses.append(.zoom(factor)) }
        }
        return lenses
    }

    /// How the session is set up for `lens`. `autoMacro` is set while 1× on a LiDAR camera has
    /// moved to the virtual camera because the object came closer than the wide lens focuses.
    public func setup(for lens: PhotoLens, autoMacro: Bool = false) -> PhotoDeviceSetup {
        if lens == .wide, hasLiDARDepthCamera, !autoMacro {
            return PhotoDeviceSetup(device: .lidarDepth, zoomFactor: 1, automaticSwitching: false, depth: true)
        }
        guard virtual != .none else {
            return PhotoDeviceSetup(device: .wide, zoomFactor: 1, automaticSwitching: false, depth: false)
        }
        let factor = lens.kind == .macro ? 1 : lens.factor
        return PhotoDeviceSetup(device: .virtual, zoomFactor: min(maxZoomFactor, wideZoomFactor * factor),
                                automaticSwitching: true, depth: false)
    }
}

/// The capture device and its settings for a lens choice.
public struct PhotoDeviceSetup: Sendable, Hashable {
    public enum Device: Sendable, Hashable {
        /// `builtInLiDARDepthCamera`: the wide camera with LiDAR, depth inside every photo.
        case lidarDepth
        /// The triple, dual-wide or dual camera, which switches lenses by itself.
        case virtual
        /// `builtInWideAngleCamera`.
        case wide
    }

    public var device: Device
    /// The device's `videoZoomFactor`.
    public var zoomFactor: Double
    /// `primaryConstituentDeviceSwitchingBehavior = .auto`: macro close up, the telephoto
    /// only where it can focus.
    public var automaticSwitching: Bool
    /// `isDepthDataDeliveryEnabled` on the photo output: the HEIC carries LiDAR depth.
    public var depth: Bool
}

/// Macro for 1× on a LiDAR camera, which can't switch lenses itself: closer than the wide
/// lens focuses (from LiDAR's live depth), the session moves to the virtual camera, which
/// goes to the ultra-wide as the Camera app does; once that has settled back on the wide lens
/// for a while (the object is farther again), it returns to the LiDAR camera and its depth.
public struct AutoMacro: Sendable, Equatable {
    /// Whether the virtual camera is standing in for the LiDAR camera.
    public private(set) var engaged = false
    private var closeReadings = 0
    private var wideSince: TimeInterval?

    /// Readings in a row closer than focus before switching, so a passing hand doesn't.
    public static let closeReadingsToEngage = 3
    /// Seconds on the wide lens before going back, so it doesn't flap at the edge.
    public static let secondsToRelease: TimeInterval = 1.5
    /// Engage this much inside the wide lens's minimum focus distance.
    public static let margin: Float = 0.9

    public init() {}

    /// A LiDAR reading of the middle of the view while the LiDAR camera runs. Returns `true`
    /// when the session should move to the virtual camera.
    public mutating func depthReading(meters: Float?, minimumFocusDistance: Float) -> Bool {
        guard !engaged else { return false }
        guard let meters, meters.isFinite, meters > 0, meters < minimumFocusDistance * Self.margin else {
            closeReadings = 0
            return false
        }
        closeReadings += 1
        guard closeReadings >= Self.closeReadingsToEngage else { return false }
        engaged = true
        closeReadings = 0
        wideSince = nil
        return true
    }

    /// Which lens the virtual camera is using, at `time` (seconds). Returns `true` when the
    /// session should go back to the LiDAR camera.
    public mutating func activeLens(isUltraWide: Bool, at time: TimeInterval) -> Bool {
        guard engaged else { return false }
        if isUltraWide {
            wideSince = nil
            return false
        }
        let since = wideSince ?? time
        wideSince = since
        guard time - since >= Self.secondsToRelease else { return false }
        reset()
        return true
    }

    /// The person chose a lens: start over.
    public mutating func reset() {
        engaged = false
        closeReadings = 0
        wideSince = nil
    }
}

/// Scan's lens, macro and focus-lock state, shared by the camera page's lens choice and
/// Camera Control's lens picker (E-Control). `PhotoCamera` owns one and acts on `select(_:)`;
/// previews and tests make their own.
@MainActor @Observable
public final class PhotoControls {
    public private(set) var lenses: [PhotoLens]
    public private(set) var selected: PhotoLens
    /// The ultra-wide is the active lens: the *Macro* badge shows.
    public internal(set) var isMacroActive: Bool
    /// Focus and exposure are held where the person long-pressed ("AE/AF Lock").
    public internal(set) var focusLocked: Bool
    /// Photos taken now carry LiDAR depth.
    public internal(set) var carriesDepth: Bool

    @ObservationIgnored var onSelect: (@MainActor (PhotoLens) -> Void)?

    public init(lenses: [PhotoLens], selected: PhotoLens? = nil, isMacroActive: Bool = false,
                focusLocked: Bool = false, carriesDepth: Bool = false) {
        self.lenses = lenses
        self.selected = selected ?? (lenses.contains(.wide) ? .wide : lenses.first ?? .wide)
        self.isMacroActive = isMacroActive
        self.focusLocked = focusLocked
        self.carriesDepth = carriesDepth
    }

    public convenience init(hardware: PhotoLensHardware) {
        self.init(lenses: hardware.lenses, carriesDepth: hardware.setup(for: .wide).depth)
    }

    /// Chooses a lens; one not on offer is ignored.
    public func select(_ lens: PhotoLens) {
        guard lenses.contains(lens), lens != selected else { return }
        selected = lens
        onSelect?(lens)
    }

    func update(lenses: [PhotoLens]) {
        self.lenses = lenses
        if !lenses.contains(selected) { selected = lenses.contains(.wide) ? .wide : lenses.first ?? .wide }
    }
}
