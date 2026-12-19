// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// Build Model, a dark cover (forge `docs/scanning.md`): the review, then the build's progress
/// with Stop, then the model with its choices and Use This Model, which saves the project and
/// puts the model on the plate. Failures say why in plain words, with Walk Around Instead or Try
/// Again and Ask My Mac Instead. The stage sits over the choices on a phone and beside them on
/// a wide window or a phone on its side.
struct ScanBuildView: View {
    @Bindable var session: ScanModelSession
    /// Called with what was saved; the caller puts it on the plate.
    let onUse: (ScanModelSession.Saved) -> Void
    let onClose: () -> Void
    /// Closes this and starts a guided Object Capture; nil where the device can't.
    var onWalkAround: (() -> Void)?
    /// Closes this to add photos to the scan: from the camera, Photos or Files.
    var onAddPhotos: ((ScanReview.PhotoSource) -> Void)?

    @Environment(ProjectsStore.self) private var projects
    @State private var layout: WorkspaceLayout = .compact
    @State private var isCompactHeight = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showsError = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(isReviewing
                                 ? Text("Review", tableName: "Create", comment: "Build Model: the review's title")
                                 : Text("Build Model", tableName: "Create", comment: "Build Model: the title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .environment(\.workspaceLayout, layout)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            layout = WorkspaceLayout(width: size.width)
            isCompactHeight = WorkspaceLayout.isCompactHeight(size.height)
        }
        .alert(Text("Couldn’t Save the Model", tableName: "Create", comment: "Build Model: saving failed"),
               isPresented: $showsError, presenting: errorMessage) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Build Model: closes the alert") }
        } message: { message in
            Text(verbatim: message)
        }
        .onChange(of: errorMessage) { _, message in showsError = message != nil }
        .onChange(of: showsError) { _, shown in if !shown { errorMessage = nil } }
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("create.scan.build")
    }

    @ViewBuilder private var content: some View {
        switch session.phase {
        case .start(let onDevice):
            ScanReviewPageView(session: session, onDevice: onDevice, onBuild: { session.reconstruct() }, onAskMac: askMac,
                               onNext: { _ in
                                   session.capture.coveragePrompt = session.review.anotherPassPrompt
                                   onClose()
                               },
                               onAddPhotos: onAddPhotos)
        case .reconstructing(let fraction, let stage, let remaining):
            VStack(spacing: Tokens.Spacing.l) {
                ProgressView(value: fraction) {
                    Text(ScanModelSession.stageText(stage))
                } currentValueLabel: {
                    if let remaining, remaining > 0 {
                        Text("About \(Duration.seconds(remaining).formatted(.units(allowed: [.minutes, .seconds], width: .wide, maximumUnitCount: 1))) left",
                             tableName: "Create", comment: "Build Model: time left")
                    } else {
                        Text(fraction, format: .percent.precision(.fractionLength(0)))
                    }
                }
                .frame(maxWidth: 420)
                Text("You can leave Thingforge; it keeps building and shows its progress.", tableName: "Create",
                     comment: "Build Model: building goes on in the background")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(role: .cancel) { session.cancel() } label: {
                    Label { Text("Stop", tableName: "Create", comment: "Build Model: stops building") } icon: { Image(systemName: "xmark") }
                }
                .actionButton(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
        case .preparing:
            ProgressView { Text("Making it printable…", tableName: "Create", comment: "Build Model: repairing the mesh") }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black)
        case .failed(let message):
            ContentUnavailableView {
                Label { Text("Couldn’t Build the Model", tableName: "Create", comment: "Build Model: building failed") } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } description: {
                Text(verbatim: message)
            } actions: {
                if session.lastFailure == .processingFailed, session.source != .objectCapture, let onWalkAround {
                    Button(action: onWalkAround) {
                        Label { Text("Walk Around Instead", tableName: "Create", comment: "Build Model: Object Capture instead") } icon: {
                            Image(systemName: "rotate.3d")
                        }
                    }
                    .actionButton(.primary)
                } else {
                    Button { session.reconstruct() } label: { Text("Try Again", tableName: "Create", comment: "Build Model: builds again") }
                        .actionButton(.primary)
                }
                Button(action: askMac) {
                    session.macRequested
                        ? Text("Mac Asked to Build It", tableName: "Create", comment: "Build Model: the Mac was asked")
                        : Text("Ask My Mac Instead", tableName: "Create", comment: "Build Model: asks the Mac")
                }
                .disabled(session.macRequested)
            }
            .background(.black)
        case .ready:
            ready
        }
    }

    @ViewBuilder private var ready: some View {
        if layout == .expanded || layout == .large || isCompactHeight {
            HStack(spacing: 0) {
                profile.padding()
                ScanChoicesFormView(session: session, onAskMac: askMac)
                    .frame(width: layout == .large ? 420 : 360)
            }
            .background(.black)
        } else {
            VStack(spacing: 0) {
                profile
                    .frame(height: layout == .medium ? 320 : 240)
                    .padding()
                ScanChoicesFormView(session: session, onAskMac: askMac)
            }
            .background(.black)
        }
    }

    @ViewBuilder private var profile: some View {
        if let profile = session.profile {
            ScanProfile(silhouette: profile.path, bounds: profile.bounds, flatBase: session.flatBase, cutHeight: session.cutHeight)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) {
                if case .reconstructing = session.phase { session.cancel() }
                onClose()
            }
            .accessibilityIdentifier("create.scan.close")
        }
        if isReviewing {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(action: askMac) {
                        Label {
                            session.macRequested
                                ? Text("Mac Asked for Full Detail", tableName: "Create", comment: "Build Model: the Mac was asked")
                                : Text("Ask My Mac for Full Detail", tableName: "Create", comment: "Build Model: asks the Mac")
                        } icon: {
                            Image(systemName: "desktopcomputer")
                        }
                    }
                    .disabled(session.macRequested)
                    if session.source == .photos, let onWalkAround {
                        Button(action: onWalkAround) {
                            Label { Text("Walk Around Instead", tableName: "Create", comment: "Build Model: Object Capture instead") } icon: {
                                Image(systemName: "rotate.3d")
                            }
                        }
                    }
                } label: {
                    Label { Text("More", tableName: "Create", comment: "Build Model: the More menu") } icon: { Image(systemName: "ellipsis") }
                }
            }
        }
        if session.phase == .ready {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: use) { Text("Use This Model", tableName: "Create", comment: "Build Model: saves and opens the plate") }
                    .prominentButton(.glass)
                    .disabled(isSaving || session.result == nil)
                    .accessibilityIdentifier("create.scan.use")
            }
        }
    }

    private var isReviewing: Bool {
        if case .start = session.phase { return true }
        return false
    }

    private func use() {
        isSaving = true
        let location = projects.saveLocation
        Task {
            defer { isSaving = false }
            do {
                onUse(try await session.save(to: location))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func askMac() {
        do { try session.askMacForDetail() } catch { errorMessage = error.localizedDescription }
    }
}
