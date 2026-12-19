// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ModelViewer
import SwiftUI

/// The camera's controls at the canvas's top corner, in one vertical glass group: Home, Fit All
/// and the View menu (the standard views, Zoom In and Zoom Out).
struct PlateViewControlsView: View {
    let editor: PlateEditor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassButtonGroup(axis: .vertical) {
            Button {
                editor.goHome(animated: !reduceMotion)
            } label: {
                Label { Text("Home", tableName: "Plate", comment: "Plate: back to the starting view") } icon: { Image(systemName: "scope") }
            }
            .disabled(editor.cameraIsHome)
            .help(Text("Home (⌘0)", tableName: "Plate", comment: "Plate: Home's pointer help"))
            .accessibilityIdentifier("plate.home")
            Button {
                editor.fitObjects(animated: !reduceMotion)
            } label: {
                Label { Text("Fit All", tableName: "Plate", comment: "Plate: frames every object") } icon: { Image(systemName: "viewfinder") }
            }
            .disabled(editor.plate.objects.isEmpty)
            .accessibilityIdentifier("plate.fit-all")
            Menu {
                Section {
                    ForEach(StandardView.allCases) { view in
                        Button { editor.show(view, animated: !reduceMotion) } label: { Self.name(of: view) }
                    }
                }
                Section {
                    Button { editor.zoom(by: OrbitCamera.zoomStep) } label: {
                        Label { Text("Zoom In", tableName: "Plate", comment: "Plate: View menu") } icon: { Image(systemName: "plus.magnifyingglass") }
                    }
                    Button { editor.zoom(by: 1 / OrbitCamera.zoomStep) } label: {
                        Label { Text("Zoom Out", tableName: "Plate", comment: "Plate: View menu") } icon: { Image(systemName: "minus.magnifyingglass") }
                    }
                }
            } label: {
                Label { Text("View", tableName: "Plate", comment: "Plate: the menu of standard views") } icon: { Image(systemName: "cube") }
            }
            .accessibilityIdentifier("plate.view")
        }
        // The group keeps its 44 pt targets: its glyphs grow no further, and a long press shows them large.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityShowsLargeContentViewer()
    }

    static func name(of view: StandardView) -> Text {
        switch view {
        case .front: Text("Front", tableName: "Plate", comment: "Plate: View menu, a standard view")
        case .back: Text("Back", tableName: "Plate", comment: "Plate: View menu, a standard view")
        case .left: Text("Left", tableName: "Plate", comment: "Plate: View menu, a standard view")
        case .right: Text("Right", tableName: "Plate", comment: "Plate: View menu, a standard view")
        case .top: Text("Top", tableName: "Plate", comment: "Plate: View menu, a standard view")
        case .isometric: Text("Isometric", tableName: "Plate", comment: "Plate: View menu, a standard view")
        }
    }
}
