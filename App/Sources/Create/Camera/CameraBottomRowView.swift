// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI
import UIKit

/// Camera's bottom row under the tray: the last photo with the count (it opens the panel at
/// the photos), Part · Scan on a glass capsule, and Type. The row isn't a kit piece (kit gap 5).
/// At the accessibility sizes the switch shows its symbols alone and says its words.
struct CameraBottomRowView: View {
    @Bindable var session: CaptureSession
    var axis: Axis = .horizontal
    let onLastCapture: () -> Void
    let onType: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = axis == .horizontal ? AnyLayout(HStackLayout(spacing: Tokens.Spacing.m)) : AnyLayout(VStackLayout(spacing: Tokens.Spacing.l))
        layout {
            lastCapture
            if axis == .horizontal { Spacer(minLength: 0) }
            CameraModeSwitchView(goal: $session.goal, iconsOnly: typeSize.isAccessibilitySize)
            if axis == .horizontal { Spacer(minLength: 0) }
            type
        }
    }

    private var lastCapture: some View {
        LastCaptureButton(Text("Photos", tableName: "Create", comment: "Camera: the draft's photos"), count: session.record.photos.count,
                          action: onLastCapture) {
            CameraThumbnailView(url: session.photoURLs.last)
        }
        // A picture-sized control: its count stays the thumbnail's size, and a long press shows
        // it large (UI-44, SWIFTUI-84).
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("create.camera.last-capture")
    }

    private var type: some View {
        Button(action: onType) {
            Label { Text("Type", tableName: "Create", comment: "Camera: closes the camera for the typing page") } icon: {
                Image(systemName: "keyboard")
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .accessibilityHint(Text("Opens the typing page, keeping everything", tableName: "Create", comment: "Camera: Type's hint"))
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("create.camera.type")
    }
}
