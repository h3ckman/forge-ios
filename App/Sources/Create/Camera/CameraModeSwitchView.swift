// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// Part · Scan as the kit's floating mode switch; a change animates the camera's controls. At the
/// accessibility sizes, and in a phone's side column, it shows its symbols and says its words.
struct CameraModeSwitchView: View {
    @Binding var goal: CaptureGoal
    var iconsOnly = false

    var body: some View {
        Group {
            if iconsOnly {
                modeSwitch.labelStyle(.iconOnly)
            } else {
                modeSwitch.labelStyle(.titleOnly)
            }
        }
        .accessibilityHint(Text(goal.summary))
        .accessibilityIdentifier("create.camera.mode")
    }

    private var modeSwitch: some View {
        FloatingModeSwitch(Text("Goal", tableName: "Create", comment: "Camera: Part or Scan, spoken"), selection: $goal.animation(.snappy)) {
            ForEach(CaptureGoal.allCases) { goal in
                Label { Text(goal.title) } icon: { Image(systemName: goal == .part ? "cube" : "view.3d") }
                    .tag(goal)
            }
        }
    }
}
