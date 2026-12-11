// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ModelViewer

// The Workspace at every layout class and a large text size (forge docs/ui-design.md,
// "Testing all sizes"). Previews draw the real RealityKit canvas. "Sliced" uses the
// stand-in slicer; "Preview mode" slices the test cube with the real engine first.

@MainActor private func previewModel(slicer: any PlateSlicing = StandInSlicer(stageDelay: .zero)) -> WorkspaceModel {
    let model = WorkspaceModel(title: "Preview", slicer: slicer, activity: SliceActivity(isEnabled: false))
    model.addTestCube()
    model.editor.add([ImportedObject(name: "Bracket", mesh: .box(size: [60, 20, 35]))])
    return model
}

/// A Workspace that slices as soon as its profiles load, then optionally opens Preview.
private struct SlicedWorkspace: View {
    @State var model: WorkspaceModel
    var opensPreview = false

    var body: some View {
        WorkspaceView(model: model)
            .task {
                await model.loadProfiles()
                model.startSlice()
                await model.waitForSlice()
                if opensPreview, model.hasGCode { model.mode = .preview }
            }
    }
}

#Preview("Compact", traits: .fixedLayout(width: 393, height: 852)) {
    WorkspaceView(model: previewModel())
}

#Preview("Compact height", traits: .fixedLayout(width: 852, height: 393)) {
    WorkspaceView(model: previewModel())
}

#Preview("Medium", traits: .fixedLayout(width: 744, height: 1133)) {
    WorkspaceView(model: previewModel())
}

#Preview("Expanded", traits: .fixedLayout(width: 1180, height: 820)) {
    WorkspaceView(model: previewModel())
}

#Preview("Large", traits: .fixedLayout(width: 1366, height: 1024)) {
    WorkspaceView(model: previewModel())
}

#Preview("Large text", traits: .fixedLayout(width: 393, height: 852)) {
    WorkspaceView(model: previewModel())
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Empty plate", traits: .fixedLayout(width: 1180, height: 820)) {
    WorkspaceView(model: WorkspaceModel(title: "Empty", slicer: StandInSlicer()))
}

#Preview("Sliced, compact", traits: .fixedLayout(width: 393, height: 852)) {
    SlicedWorkspace(model: previewModel())
}

#Preview("Sliced, expanded", traits: .fixedLayout(width: 1180, height: 820)) {
    SlicedWorkspace(model: previewModel())
}

#Preview("Sliced, large text", traits: .fixedLayout(width: 393, height: 852)) {
    SlicedWorkspace(model: previewModel())
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Preview mode, compact", traits: .fixedLayout(width: 393, height: 852)) {
    SlicedWorkspace(model: previewModel(slicer: SlicerEngines.default), opensPreview: true)
}

#Preview("Preview mode, compact height", traits: .fixedLayout(width: 852, height: 393)) {
    SlicedWorkspace(model: previewModel(slicer: SlicerEngines.default), opensPreview: true)
}

#Preview("Preview mode, medium", traits: .fixedLayout(width: 744, height: 1133)) {
    SlicedWorkspace(model: previewModel(slicer: SlicerEngines.default), opensPreview: true)
}

#Preview("Preview mode, expanded", traits: .fixedLayout(width: 1180, height: 820)) {
    SlicedWorkspace(model: previewModel(slicer: SlicerEngines.default), opensPreview: true)
}

#Preview("Preview mode, large", traits: .fixedLayout(width: 1366, height: 1024)) {
    SlicedWorkspace(model: previewModel(slicer: SlicerEngines.default), opensPreview: true)
}
