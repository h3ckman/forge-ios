// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer

/// The Workspace's seam for slicing. Today only `StandInSlicer` conforms; when SlicerKit
/// 0.1.0 is published (gate G1) an adapter around `SlicingSession` takes its place and the
/// screen doesn't change (forge-ios#12, forge docs/architecture.md "SlicerKit"). Nothing here
/// names a slicer setting: process and filament are profile names the slicer offers.
protocol PlateSlicing: Sendable {
    /// Shown wherever a result appears ("1 h 52 m · 18 g · OrcaSlicer 2.5.3").
    var name: String { get }
    var version: String { get }
    /// Whether this is a placeholder whose numbers mean nothing (the stand-in).
    var isStandIn: Bool { get }
    var processes: [String] { get }
    var filaments: [String] { get }
    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error>
}

struct SliceRequest: Sendable {
    var plate: Plate
    var process: String
    var filament: String
}

enum SliceEvent: Sendable {
    /// 0…1, and what's happening ("Slicing layers").
    case progress(Double, String)
    case finished(SliceResult)
}

struct SliceResult: Sendable, Equatable {
    var duration: TimeInterval
    var filamentGrams: Double
    var layers: Int
    var slicer: String
    var slicerVersion: String
    var warnings: [String]
}

/// A stand-in that pretends to slice: it walks through the stages and gives rough numbers
/// from the models' volume, so the Workspace can be built and tested before G1. Its results
/// say so; nothing it makes can be printed.
struct StandInSlicer: PlateSlicing {
    var name: String { String(localized: "Stand-in slicer") }
    var version: String { "0" }
    var isStandIn: Bool { true }
    var processes: [String] { ["0.12 mm Detail", "0.20 mm Standard", "0.28 mm Draft"] }
    var filaments: [String] { ["PLA", "PETG", "TPU"] }
    /// Seconds per stage; tests set it to zero.
    var stageDelay: Duration = .milliseconds(350)

    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error> {
        let delay = stageDelay
        let name = self.name
        return AsyncThrowingStream { continuation in
            let task = Task {
                let stages = [
                    String(localized: "Preparing models"), String(localized: "Slicing layers"),
                    String(localized: "Generating supports"), String(localized: "Writing G-code"),
                ]
                for (i, stage) in stages.enumerated() {
                    continuation.yield(.progress(Double(i) / Double(stages.count), stage))
                    try await Task.sleep(for: delay)
                }
                continuation.yield(.finished(Self.estimate(request, slicer: name, version: version)))
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Rough numbers: about a third of the volume is extruded, PLA at 1.24 g/cm³, 12 mm³/s.
    static func estimate(_ request: SliceRequest, slicer: String, version: String) -> SliceResult {
        let volume = request.plate.objects.reduce(0) { $0 + $1.volume }
        let height = request.plate.objects.map { $0.worldBounds.max.z }.max() ?? 0
        let layerHeight = Double(request.process.split(separator: " ").first ?? "0.2") ?? 0.2
        let extruded = volume * 0.35
        return SliceResult(
            duration: extruded / 12 + height / layerHeight * 6,
            filamentGrams: extruded / 1000 * 1.24,
            layers: Int((height / layerHeight).rounded(.up)),
            slicer: slicer,
            slicerVersion: version,
            warnings: [String(localized: "Placeholder numbers: real slicing arrives with SlicerKit.")])
    }
}
