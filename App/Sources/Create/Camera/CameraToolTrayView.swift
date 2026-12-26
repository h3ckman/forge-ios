// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import SwiftUI

/// The tray (`kit.capture-tool-tray`): Import and Measure before the shutter, the goal's two
/// tools after it. Part: Enter a Size and Guide Me. Scan: Photos and Walk Around (only where
/// Object Capture runs; off once its images exist). While measuring, the shutter alone, as **+**.
/// A tool with more choices does its main thing on a tap and shows the rest when held, as
/// Camera's controls do: Import (Import a Model; New Plate, Test Cube) and Photos (From Photos;
/// From Files).
struct CameraToolTrayView: View {
    @Bindable var controller: CameraController
    let session: CaptureSession
    var axis: Axis = .horizontal
    let onImportModel: () -> Void
    let onNewPlate: () -> Void
    let onTestCube: () -> Void
    let onWalkAround: () -> Void

    var body: some View {
        CaptureToolTray(axis: axis) {
            shutter
        } leading: {
            if !controller.isMeasuring {
                importTool
                measureTool
            }
        } trailing: {
            if !controller.isMeasuring {
                goalTools
            }
        }
    }

    // MARK: The shutter

    private var shutter: some View {
        CaptureShutter(controller.isMeasuring
                       ? Text("Add Measuring Point", tableName: "Create", comment: "Camera: the shutter while measuring")
                       : Text("Take Photo", tableName: "Create", comment: "Camera: the shutter")) {
            controller.shutter()
        }
        .overlay {
            if controller.isMeasuring {
                Image(systemName: "plus")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(.black)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .disabled(!controller.isLive || session.isBeingSaved)
        .accessibilityIdentifier("create.camera.shutter")
    }

    // MARK: Before the shutter

    private var importTool: some View {
        Button(action: onImportModel) {
            Label { Text("Import", tableName: "Create", comment: "Camera: imports a model") } icon: {
                Image(systemName: "square.and.arrow.down")
            }
        }
        .contextMenu {
            Button(action: onImportModel) {
                Label { Text("Import a Model", tableName: "Create", comment: "Camera: imports a model from Files") } icon: {
                    Image(systemName: "square.and.arrow.down")
                }
            }
            Button(action: onNewPlate) {
                Label { Text("New Plate", tableName: "Create", comment: "Camera: an empty plate") } icon: { Image(systemName: "square.dashed") }
            }
            Button(action: onTestCube) {
                Label { Text("Test Cube", tableName: "Create", comment: "Camera: a plate with the test cube") } icon: { Image(systemName: "cube") }
            }
        }
        .accessibilityLabel(Text("Import a Model", tableName: "Create", comment: "Camera: Import, spoken"))
        .accessibilityHint(Text("STL, 3MF or OBJ from Files. Hold for a new plate or the test cube.", tableName: "Create",
                                comment: "Camera: Import's hint"))
        .accessibilityIdentifier("create.camera.import")
    }

    private var measureTool: some View {
        Toggle(isOn: $controller.measuringToggle) {
            Label { Text("Measure", tableName: "Create", comment: "Camera: measures with LiDAR") } icon: { Image(systemName: "ruler") }
        }
        .accessibilityHint(controller.camera?.canMeasure == true
                           ? Text("Place two points on the camera view", tableName: "Create", comment: "Camera: Measure's hint with LiDAR")
                           : Text("Enter a size", tableName: "Create", comment: "Camera: Measure's hint without LiDAR"))
        .accessibilityIdentifier("create.camera.measure")
    }

    // MARK: After the shutter

    @ViewBuilder private var goalTools: some View {
        switch session.goal {
        case .part:
            Button { controller.entry = .typed(nil) } label: {
                Label { Text("Enter a Size", tableName: "Create", comment: "Camera: types a measurement") } icon: { Image(systemName: "number") }
            }
            .accessibilityIdentifier("create.camera.enter-a-size")
            Button { controller.showsGuideMe = true } label: {
                Label { Text("Guide Me", tableName: "Create", comment: "Camera: questions about the part") } icon: {
                    Image(systemName: "bubble.left.and.text.bubble.right")
                }
            }
            .accessibilityIdentifier("create.camera.guide-me")
        case .scan:
            Button { controller.showsPhotoPicker = true } label: {
                Label { Text("Photos", tableName: "Create", comment: "Camera: adds photos to the scan") } icon: {
                    Image(systemName: "photo.on.rectangle")
                }
            }
            .contextMenu {
                Button { controller.showsPhotoPicker = true } label: {
                    Label { Text("From Photos", tableName: "Create", comment: "Camera: photos from the library") } icon: {
                        Image(systemName: "photo.on.rectangle")
                    }
                }
                Button { controller.showsPhotoFiles = true } label: {
                    Label { Text("From Files", tableName: "Create", comment: "Camera: photos from Files") } icon: { Image(systemName: "folder") }
                }
            }
            .disabled(session.isBeingSaved)
            .accessibilityLabel(Text("Add Photos", tableName: "Create", comment: "Camera: Photos, spoken"))
            .accessibilityHint(Text("From Photos. Hold for Files.", tableName: "Create", comment: "Camera: Photos' hint"))
            .accessibilityIdentifier("create.camera.photos")
            if LiveCamera.supportsObjectCapture {
                Button(action: onWalkAround) {
                    Label { Text("Walk Around", tableName: "Create", comment: "Camera: starts Object Capture") } icon: {
                        Image(systemName: "rotate.3d")
                    }
                }
                .disabled(session.record.objectCaptureImages != nil || session.isBeingSaved)
                .accessibilityLabel(Text("Walk Around It with Object Capture", tableName: "Create", comment: "Camera: Walk Around, spoken"))
                .accessibilityIdentifier("create.camera.walk-around")
            }
        }
    }
}
