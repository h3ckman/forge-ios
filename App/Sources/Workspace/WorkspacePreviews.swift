// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ModelViewer

// The Workspace at every layout class and a large text size (forge docs/ui-design.md,
// "Testing all sizes"). Previews draw the real RealityKit canvas.

@MainActor private func previewModel() -> WorkspaceModel {
    let model = WorkspaceModel(title: "Preview", slicer: StandInSlicer(stageDelay: .zero))
    model.addTestCube()
    model.editor.add([ImportedObject(name: "Bracket", mesh: .box(size: [60, 20, 35]))])
    return model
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
    WorkspaceView(model: WorkspaceModel(title: "Empty"))
}
