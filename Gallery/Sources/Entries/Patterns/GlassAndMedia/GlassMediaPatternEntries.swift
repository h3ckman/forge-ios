// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Floating glass controls, overlays on media and the overlay study, the bottom accessory and live view, the live camera, and capture (Phase 0b).
enum GlassMediaPatternEntries {
    static let all: [GalleryEntry] = []
}

// MARK: - Sample data shared by the glass and media entries

extension Samples {
    /// A printer's camera, for the live camera entries.
    struct Camera: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let printer: String
        let source: CameraSource
        let state: CameraState
        let subject: PrintFeed.Subject
        let lighting: PrintFeed.Lighting
        /// Seconds since the last still, for a camera that gives snapshots.
        let stillAge: Int?
    }

    /// One camera per sample printer, each from a different source and in a different state, so a
    /// grid of them shows every kind. Offline printers' cameras are offline too.
    static func glassMediaCameras(_ conditions: SampleConditions) -> [Camera] {
        let looks: [(String, CameraSource, CameraState, PrintFeed.Subject, PrintFeed.Lighting, Int?)] = [
            ("Nozzle cam", .thisPrinter, .live, .tower, .warm, nil),
            ("Enclosure", .thisPrinter, .live, .bin, .cool, nil),
            ("Shelf camera", .network, .snapshots, .vase, .infrared, 3),
            ("Workshop", .appleHome, .live, .vase, .warm, nil),
            ("Garage door", .address, .offline, .bin, .warm, nil),
        ]
        return printers(conditions).enumerated().map { index, printer in
            let look = looks[index % looks.count]
            let state: CameraState = printer.state == .offline ? .offline : look.2
            return Camera(id: "camera-\(printer.id)", name: look.0, printer: printer.name, source: look.1, state: state,
                          subject: look.3, lighting: look.4, stillAge: look.5)
        }
    }

    /// The running print every live view shows: the Ender's temperature tower.
    static let glassMediaLayers = 300
}

extension EntryContext {
    /// The sample print's readings in the chosen units and region, at `progress`.
    func glassMediaReadout(progress: Double = 0.42, paused: Bool = false) -> PrintReadout {
        let layers = Samples.glassMediaLayers
        let layer = max(1, Int(Double(layers) * progress))
        let minutes = max(1, Int((1 - progress) * 124))
        return PrintReadout(
            title: Text(text("tower.3mf", long: "temperature-tower-petg-215-to-245.3mf")),
            progress: progress,
            layer: Text("\(number(Double(layer)))/\(number(Double(layers)))"),
            nozzle: Text(temperature(215)),
            bed: Text(temperature(60)),
            timeLeft: Text(Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))),
            state: paused ? Text(text("Paused")) : nil)
    }

    /// "Layer 128 · 25.6 mm": a layer and its height, for scrubbers.
    func glassMediaLayer(_ layer: Int) -> Text {
        Text("Layer \(number(Double(layer))) · \(length(Double(layer) * 0.2))")
    }
}

/// The five backdrops of the overlay study, as the study names them.
enum StudyBackdrop: String, CaseIterable, Identifiable {
    case bright = "Bright Photo", dark = "Dark Scene", busy = "Busy Texture", camera = "Camera Feed", plate = "3D Plate"

    var id: String { rawValue }
    var name: LocalizedStringResource { LocalizedStringResource(stringLiteral: rawValue) }

    var kind: BackdropKind {
        switch self {
        case .bright: .photo
        case .dark: .darkPhoto
        case .busy: .busyTexture
        case .camera: .cameraFeed
        case .plate: .plate
        }
    }

    static var names: [String] { allCases.map(\.rawValue) }
}
