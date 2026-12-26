// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Full screen's controls over the feed: only the shutter and a small Leave Full Screen glass
/// button; a tap on the feed also leaves. The status bar hides with it.
struct CameraFullScreenView: View {
    @Bindable var controller: CameraController

    var body: some View {
        VStack {
            HStack {
                Spacer()
                Button { controller.leaveFullScreen() } label: {
                    Label { Text("Leave Full Screen", tableName: "Create", comment: "Camera: shows the controls again") } icon: {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityIdentifier("create.camera.leave-full-screen")
            }
            Spacer()
            CaptureShutter(controller.isMeasuring
                           ? Text("Add Measuring Point", tableName: "Create", comment: "Camera: the shutter while measuring")
                           : Text("Take Photo", tableName: "Create", comment: "Camera: the shutter")) {
                controller.shutter()
            }
            .disabled(!controller.isLive || controller.session.isBeingSaved)
            .accessibilityIdentifier("create.camera.shutter")
        }
        .padding()
        .environment(\.colorScheme, .dark)
    }
}
