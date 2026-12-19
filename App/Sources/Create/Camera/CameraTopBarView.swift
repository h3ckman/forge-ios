// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeAI
import ForgeUI
import ProjectFormat
import SwiftUI

/// The top of the camera (`kit.capture-top-bar`): the X and the badges leading (the depth
/// source, Macro while the ultra-wide is active, a warm phone or a strained battery); Full
/// Screen, the goal's action (Make It for a part, Save Draft for a scan) and More trailing, in
/// one glass container. More holds the panel (Details), Guide Me and AI's level. While
/// measuring, Undo leads and Done ends it.
struct CameraTopBarView: View {
    @Bindable var controller: CameraController
    @Bindable var session: CaptureSession
    let isMaking: Bool
    let isSaving: Bool
    let onClose: () -> Void
    let onMakeIt: () -> Void
    let onSaveDraft: () -> Void

    var body: some View {
        CaptureTopBar {
            HStack(alignment: .top, spacing: Tokens.Spacing.s) {
                if controller.isMeasuring {
                    undo
                } else {
                    close
                    badges
                }
            }
        } controls: {
            GlassEffectContainer(spacing: Tokens.Spacing.s) {
                HStack(spacing: Tokens.Spacing.s) {
                    if controller.isMeasuring {
                        done
                    } else {
                        fullScreen
                        goalAction
                        more
                    }
                }
            }
        }
    }

    // MARK: Leading

    private var close: some View {
        Button(role: .close, action: onClose)
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .accessibilityIdentifier("create.camera.close")
    }

    @ViewBuilder private var undo: some View {
        if controller.canUndoMeasuring {
            Button { controller.undoMeasuring() } label: {
                Label { Text("Undo", tableName: "Create", comment: "Camera: takes back a point or a measurement") } icon: {
                    Image(systemName: "arrow.uturn.backward")
                }
            }
            .buttonStyle(.glass)
            .controlSize(.large)
            .accessibilityHint(controller.firstPoint != nil
                               ? Text("Removes the first point", tableName: "Create", comment: "Camera: Undo's hint with one point")
                               : Text("Removes the last measurement", tableName: "Create", comment: "Camera: Undo's hint"))
            .accessibilityIdentifier("create.camera.undo")
        }
    }

    @ViewBuilder private var badges: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            if controller.isLive, let backend = controller.camera?.backend {
                switch backend {
                case .lidar:
                    CaptureBadge(Text("LiDAR", tableName: "Create", comment: "Camera: the depth comes from LiDAR"),
                                 systemImage: "dot.radiowaves.forward")
                case .camera:
                    CaptureBadge(Text("Camera", tableName: "Create", comment: "Camera: no depth sensor, the camera alone"),
                                 systemImage: "camera")
                case .unavailable:
                    EmptyView()
                }
            }
            if controller.photoControls?.isMacroActive == true {
                CaptureBadge(Text("Macro", tableName: "Create", comment: "Camera: the macro lens is on"), systemImage: "camera.macro", tone: .on)
                    .accessibilityLabel(Text("Macro is on", tableName: "Create", comment: "Camera: the macro badge, spoken"))
            }
            switch controller.camera?.conditions.pressure.hint {
            case .phoneWarm:
                CaptureBadge(Text("Warm Phone", tableName: "Create", comment: "Camera: the phone is hot"), systemImage: "thermometer.sun",
                             tone: .caution)
            case .batteryStrained:
                CaptureBadge(Text("Low Battery", tableName: "Create", comment: "Camera: the battery is strained"),
                             systemImage: "battery.25percent", tone: .caution)
            case nil:
                EmptyView()
            }
        }
    }

    // MARK: Trailing

    private var done: some View {
        Button { controller.stopMeasuring() } label: {
            Text("Done", tableName: "Create", comment: "Camera: stops measuring")
        }
        .prominentButton(.glass)
        .controlSize(.large)
        .accessibilityHint(Text("Stops measuring", tableName: "Create", comment: "Camera: Done's hint while measuring"))
        .accessibilityIdentifier("create.camera.done")
    }

    private var fullScreen: some View {
        Button { controller.enterFullScreen() } label: {
            Label { Text("Full Screen", tableName: "Create", comment: "Camera: hides everything but the camera and the shutter") } icon: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .accessibilityHint(Text("Hides everything but the camera and the shutter", tableName: "Create", comment: "Camera: Full Screen's hint"))
        .accessibilityIdentifier("create.camera.full-screen")
    }

    /// Make It leads for a part: it builds when it has what it needs, else opens the typing
    /// page, which says what's missing. A scan saves its draft here; Build Model is on its line.
    @ViewBuilder private var goalAction: some View {
        switch session.goal {
        case .part:
            let makeIt = Button(action: onMakeIt) {
                Text("Make It", tableName: "Create", comment: "Camera: builds the part")
            }
            .controlSize(.large)
            .disabled((session.isEmpty && session.partShape == nil) || isMaking)
            .accessibilityIdentifier("create.camera.make-it")
            if session.partPlan.isReady {
                makeIt.prominentButton(.glass)
            } else {
                makeIt.buttonStyle(.glass)
            }
        case .scan:
            Button(action: onSaveDraft) {
                Text("Save Draft", tableName: "Create", comment: "Camera: saves the scan to Library")
            }
            .buttonStyle(.glass)
            .controlSize(.large)
            .disabled(session.isEmpty || isSaving)
            .accessibilityIdentifier("create.camera.save-draft")
        }
    }

    private var more: some View {
        CaptureMoreMenu(Text("More", tableName: "Create", comment: "Camera: the More menu")) {
            Button { controller.setPanel(true) } label: {
                Label { Text("Details", tableName: "Create", comment: "Camera: opens the panel") } icon: {
                    Image(systemName: "list.bullet.rectangle")
                }
            }
            if session.goal == .part {
                Button { controller.showsGuideMe = true } label: {
                    Label { Text("Guide Me", tableName: "Create", comment: "Camera: questions about the part") } icon: {
                        Image(systemName: "bubble.left.and.text.bubble.right")
                    }
                }
            }
            if session.tier != .none {
                Picker(selection: $session.aiAssistance) {
                    ForEach(AIAssistance.allCases, id: \.self) { step in
                        Text(step.title).tag(step)
                            .selectionDisabled(step > session.tier.maximumAssistance)
                    }
                } label: {
                    Label { Text("AI", tableName: "Create", comment: "Camera: AI's level for this draft") } icon: { Image(systemName: "sparkles") }
                }
                .pickerStyle(.menu)
            }
        }
        .accessibilityIdentifier("create.camera.more")
    }
}
