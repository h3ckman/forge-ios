// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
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
    let page: CreatePage
    let showsDetails: Bool?
    let fullScreen: Bool
    let measuring: Bool
    let photoControls: PhotoControls?
    let focusMark: FocusMark?

    init(session: CaptureSession = .sample(), page: CreatePage = .camera, goal: CaptureGoal? = nil,
         showsDetails: Bool? = nil, fullScreen: Bool = false, measuring: Bool = false,
         photoControls: PhotoControls? = nil, focusMark: FocusMark? = nil) {
        self.photoControls = photoControls
        self.focusMark = focusMark
        if let goal { session.goal = goal }
        self.session = session
        self.page = page
        self.showsDetails = showsDetails
        self.fullScreen = fullScreen
        self.measuring = measuring
    }

    var body: some View {
        NavigationStack {
            CreateView(session: session, page: page, drawsCamera: false, showsDetails: showsDetails,
                       fullScreen: fullScreen, measuring: measuring, photoControls: photoControls, focusMark: focusMark)
                .navigationTitle("Create")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Settings", systemImage: "gearshape") {}
                    }
                }
        }
        .measuresWorkspaceLayout()
    }
}

#Preview("Typing page · empty") {
    CreatePreviewHost(session: CaptureSession(), page: .typing)
}

#Preview("Typing page · described") {
    CreatePreviewHost(page: .typing)
}

#Preview("Typing page · large text") {
    CreatePreviewHost(page: .typing)
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Camera · Part") {
    CreatePreviewHost()
}

#Preview("Camera · Scan") {
    CreatePreviewHost(goal: .scan)
}

#Preview("Camera · Scan, macro and a focus lock") {
    CreatePreviewHost(goal: .scan,
                      photoControls: PhotoControls(lenses: PhotoLensHardware.proWithLiDAR.lenses, isMacroActive: true),
                      focusMark: FocusMark(point: CGPoint(x: 200, y: 330), locked: true))
}

#Preview("Camera · panel") {
    CreatePreviewHost(showsDetails: true)
}

#Preview("Camera · full screen") {
    CreatePreviewHost(fullScreen: true)
}

#Preview("Camera · measuring") {
    CreatePreviewHost(measuring: true)
}

#Preview("Camera · large text") {
    CreatePreviewHost()
        .environment(\.dynamicTypeSize, .accessibility3)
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
