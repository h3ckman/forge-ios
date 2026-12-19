// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// Where the camera would be when there's no picture (`kit.capture-states`, UI-26): while it
/// starts, only the dark field, so the controls draw at once and the camera fades in over it
/// (forge-ios#230); with no camera (the Simulator, a device without one) or with access off,
/// what's wrong, what still works, and Open Settings when access is off. The camera only runs
/// once the person opens it (D-36).
struct CameraUnavailableView: View {
    enum Reason: Equatable {
        case starting, noCamera, denied
    }

    let reason: Reason
    /// A phone on its side: just the title, clear of the controls.
    var isCompactHeight = false

    var body: some View {
        ZStack {
            Color(white: 0.08).ignoresSafeArea()
            if reason == .starting {
                Color.clear
                    .accessibilityElement()
                    .accessibilityLabel(Text("Starting the camera", tableName: "Create", comment: "Camera: VoiceOver while it starts"))
            } else {
                ContentUnavailableView {
                    Label {
                        reason == .denied
                            ? Text("Camera Access Is Off", tableName: "Create", comment: "Camera: access is turned off")
                            : Text("No Camera Here", tableName: "Create", comment: "Camera: this device has none")
                    } icon: {
                        Image(systemName: reason == .denied ? "video.slash" : "camera")
                    }
                } description: {
                    if !isCompactHeight { description }
                } actions: {
                    if reason == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                        Link(destination: url) {
                            Text("Open Settings", tableName: "Create", comment: "Camera: opens the app's settings to allow the camera")
                        }
                        .prominentButton(.glass)
                    }
                }
                .frame(maxWidth: 420)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                // Clear of the top bar and the tray, which stay over it.
                .padding(.bottom, isCompactHeight ? 0 : 200)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var description: some View {
        if reason == .denied {
            Text("Turn on camera access in Settings to photograph and measure. You can still describe the part or type its measurements.",
                 tableName: "Create", comment: "Camera: what access is for and what still works")
            Text("Thingforge uses the camera only while you measure or scan. Photos stay on this device.",
                 tableName: "Create", comment: "Camera: the privacy line when access is off")
        } else {
            Text("Describe the part or type its measurements. Photos, measuring, and Object Capture use the camera on iPhone and iPad.",
                 tableName: "Create", comment: "Camera: what works without a camera")
        }
    }
}
