// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// While measuring, the last measurement over the bottom of the feed, as Measure keeps its last
/// line in view: its name, value and where it came from ("Wall · 4.2 mm · LiDAR ±1 mm"). A
/// reading too rough to use says so in words and with its symbol, never by color alone (UI-42).
/// Undo takes it back.
struct MeasuringReadoutView: View {
    let session: CaptureSession

    private var last: (label: String, reading: DimensionReading)? {
        guard let id = session.lastMeasurement else { return nil }
        for dimension in session.record.dimensions {
            if let reading = dimension.readings.first(where: { $0.id == id }) { return (dimension.label, reading) }
        }
        return nil
    }

    var body: some View {
        if let last {
            let rough = ReadingText.isTooUncertain(last.reading)
            InstructionCapsule(rough
                               ? Text("\(last.label) · \(ReadingText.full(last.reading)) · too rough: measure by hand", tableName: "Create",
                                      comment: "Camera: the last measurement, too uncertain to use")
                               : Text("\(last.label) · \(ReadingText.full(last.reading))", tableName: "Create",
                                      comment: "Camera: the last measurement, its name and reading"),
                               systemImage: rough ? "exclamationmark.triangle.fill" : "ruler")
                .accessibilityIdentifier("create.camera.last-measurement")
        }
    }
}
