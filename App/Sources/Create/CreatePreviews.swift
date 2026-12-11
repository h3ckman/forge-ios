// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

extension CaptureSession {
    /// A capture part-way through: a description, a LiDAR reading corrected by calipers, a
    /// LiDAR-only reading, and prompts still open. For previews and snapshot tests.
    static func sample() -> CaptureSession {
        let t0 = Date(timeIntervalSince1970: 1_796_916_720)
        return CaptureSession(record: CaptureRecord(
            created: t0,
            description: String(localized: "A hook for a 25 mm rail that holds a headphone band"),
            dimensions: [
                PartDimension(label: DimensionPrompt.holdsWidth.label, prompt: DimensionPrompt.holdsWidth.id, readings: [
                    DimensionReading(valueMM: 27, source: .lidar, toleranceMM: 9, taken: t0),
                    DimensionReading(valueMM: 25.2, source: .typed, taken: t0.addingTimeInterval(40)),
                ]),
                PartDimension(label: DimensionPrompt.width.label, prompt: DimensionPrompt.width.id, readings: [
                    DimensionReading(valueMM: 42.1, source: .lidar, toleranceMM: 8, taken: t0.addingTimeInterval(80)),
                ]),
                PartDimension(label: String(localized: "Lip depth"), readings: [
                    DimensionReading(valueMM: 6, source: .aiInferred, taken: t0.addingTimeInterval(90)),
                ]),
            ]
        ))
    }
}

/// The Create tab as it sits in the app: inside its tab's navigation stack.
struct CreatePreviewHost: View {
    let session: CaptureSession
    let showsDetails: Bool?

    init(session: CaptureSession = .sample(), showsDetails: Bool? = nil, mode: CaptureMode? = nil) {
        if let mode { session.mode = mode }
        self.session = session
        self.showsDetails = showsDetails
    }

    var body: some View {
        NavigationStack {
            CreateView(session: session, drawsCamera: false, showsDetails: showsDetails)
                .navigationTitle("Create")
        }
        .measuresWorkspaceLayout()
    }
}

#Preview("Create · empty") {
    CreatePreviewHost(session: CaptureSession())
}

#Preview("Create · in progress") {
    CreatePreviewHost()
}

#Preview("Create · details") {
    CreatePreviewHost(showsDetails: true)
}

#Preview("Create · large text") {
    CreatePreviewHost()
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Create · Measure") {
    CreatePreviewHost(mode: .measure)
}

#Preview("Create · Scan") {
    CreatePreviewHost(mode: .scan)
}

#Preview("Create · Describe") {
    CreatePreviewHost(mode: .describe)
}

#Preview("Create · Custom") {
    CreatePreviewHost(mode: .custom)
}

#Preview("Describe: guided questions") {
    DescribeChat(session: CaptureSession())
}

#Preview("Name a LiDAR measurement") {
    let session = CaptureSession.sample()
    session.pendingMeasurement = .init(valueMM: 31.4, toleranceMM: 8)
    return DimensionEntrySheet(session: session, entry: .naming)
}

#Preview("Name a LiDAR measurement · too uncertain") {
    let session = CaptureSession.sample()
    session.pendingMeasurement = .init(valueMM: 23.7, toleranceMM: 10)
    return DimensionEntrySheet(session: session, entry: .naming)
}
