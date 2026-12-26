// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ProjectFormat
import SwiftUI
import TipKit

/// The camera's panel, titled with the description or "New Part" (`native.form-sheets`): a
/// `Form` of the description with its starters, the goal's section (Guide Me for a part; a
/// scan's tips, Add Photos and Build Model), the sizes with where each came from and the ones
/// still wanted typed in place, the photos, and AI's level. An inspector column beside the
/// camera on wide windows; a sheet on narrow ones, with its X. Sheets it opens come from it.
struct CapturePanelView: View {
    @Bindable var controller: CameraController
    @Bindable var session: CaptureSession
    /// In the inspector column, where the title and X are the form's first row: an inspector's
    /// toolbar joins the cover's bar, which the camera hides.
    var inColumn = false
    let onBuildModel: (() -> Void)?
    @FocusState private var focus: TypingField?
    @State private var picked = DescriptionStarter.allCases.map { _ in false }

    private static let photosID = "photos"

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                Form {
                    if inColumn { columnHeader }
                    describe
                    goalSection
                    dimensions
                    photos.id(Self.photosID)
                    AIAssistanceSection(assistance: $session.aiAssistance, tier: session.tier)
                }
                // Another draft gets fields of its own, as on the typing page.
                .id(ObjectIdentifier(session))
                .formStyle(.grouped)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: controller.panelShowsPhotos, initial: true) { _, shows in
                    guard shows else { return }
                    controller.panelShowsPhotos = false
                    withAnimation { reader.scrollTo(Self.photosID, anchor: .top) }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !inColumn {
                    ToolbarItem(placement: .topBarTrailing) { close }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button { focus = nil } label: { Text("Done", tableName: "Create", comment: "Camera panel: puts the keyboard away") }
                }
            }
        }
        .onChange(of: picked) { _, picked in
            guard let index = picked.firstIndex(of: true) else { return }
            session.description = DescriptionStarter.allCases[index].text
            self.picked = DescriptionStarter.allCases.map { _ in false }
            focus = .description
        }
        .accessibilityIdentifier("create.camera.panel")
    }

    private var title: Text {
        Text(verbatim: PanelTitle.text(for: session.description))
    }

    private var close: some View {
        Button(role: .close) { controller.setPanel(false) }
            .accessibilityIdentifier("create.camera.panel.close")
    }

    private var columnHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            title.font(.headline).lineLimit(2).accessibilityAddTraits(.isHeader)
            Spacer(minLength: Tokens.Spacing.s)
            close.labelStyle(.iconOnly).buttonStyle(.glass).buttonBorderShape(.circle)
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: Tokens.Spacing.s, leading: Tokens.Spacing.xs, bottom: 0, trailing: Tokens.Spacing.xs))
    }

    // MARK: Description

    private var describe: some View {
        Section {
            TextField(text: $session.description, prompt: prompt, axis: .vertical) {
                Text("Description", tableName: "Create", comment: "Camera panel: the description field's name")
            }
            .lineLimit(2...6)
            .focused($focus, equals: .description)
            if session.description.isEmpty {
                FlowLayout {
                    ForEach(Array(DescriptionStarter.allCases.enumerated()), id: \.offset) { index, starter in
                        Toggle(isOn: $picked[index]) { Text(verbatim: starter.title) }
                            .toggleStyle(.chip)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Ways to start", tableName: "Create", comment: "Camera panel: the starter chips"))
            }
        } header: {
            Text("Description", tableName: "Create", comment: "Camera panel: the description's section")
        }
    }

    private var prompt: Text {
        session.goal == .scan
            ? Text("What are you scanning?", tableName: "Create", comment: "Camera panel: the description's prompt for a scan")
            : Text("What is it, and what does it fit?", tableName: "Create", comment: "Camera panel: the description's prompt for a part")
    }

    // MARK: The goal

    @ViewBuilder private var goalSection: some View {
        Section {
            switch session.goal {
            case .part:
                TipView(PartGoalTip())
                Button { controller.showsGuideMe = true } label: {
                    Label { Text("Guide Me", tableName: "Create", comment: "Camera panel: questions about the part") } icon: {
                        Image(systemName: "bubble.left.and.text.bubble.right")
                    }
                }
            case .scan:
                TipView(ScanGoalTip())
                scanRows
            }
        } header: {
            Text(verbatim: session.goal.title)
        } footer: {
            Text(verbatim: session.goal.summary)
        }
    }

    @ViewBuilder private var scanRows: some View {
        let objectCaptureDone = session.record.objectCaptureImages != nil
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            if objectCaptureDone {
                Label { Text("Object Capture images saved", tableName: "Create", comment: "Camera panel: a walk-around was saved") } icon: {
                    Image(systemName: "rotate.3d")
                }
            } else {
                PhotoCountLine(count: session.record.photos.count, adding: session.photosBeingAdded)
            }
            if let gap = session.coveragePrompt {
                Label(CoverageText.prompt(gap), systemImage: "camera.viewfinder")
                    .font(.subheadline.bold())
            }
            Text(LiveCamera.supportsObjectCapture
                 ? "Take photos all round, or Walk Around for a guided Object Capture. Soft light, a plain background, the object still."
                 : "Take photos all round (20 or more, two heights): soft light, a plain background, the object still. Object Capture needs a device with LiDAR.",
                 tableName: "Create", comment: "Camera panel: what makes a good scan")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        Menu {
            Button { controller.showsPhotoPicker = true } label: {
                Label { Text("From Photos", tableName: "Create", comment: "Camera panel: photos from the library") } icon: {
                    Image(systemName: "photo.on.rectangle")
                }
            }
            Button { controller.showsPhotoFiles = true } label: {
                Label { Text("From Files", tableName: "Create", comment: "Camera panel: photos from Files") } icon: { Image(systemName: "folder") }
            }
        } label: {
            Label { Text("Add Photos", tableName: "Create", comment: "Camera panel: adds photos to the scan") } icon: {
                Image(systemName: "plus.rectangle.on.rectangle")
            }
        }
        .disabled(session.isBeingSaved)
        if let onBuildModel {
            Button(action: onBuildModel) {
                Label { Text("Build Model", tableName: "Create", comment: "Camera panel: builds a model from the scan") } icon: {
                    Image(systemName: "cube.transparent")
                }
            }
            .accessibilityIdentifier("create.camera.panel.build-model")
        }
    }

    // MARK: Sizes

    private var dimensions: some View {
        Section {
            if session.sizeRows.isEmpty {
                Text("No measurements yet. Measure with the camera, or type what your calipers say.", tableName: "Create",
                     comment: "Camera panel: no sizes yet")
                    .foregroundStyle(.secondary)
            }
            ForEach(session.sizeRows) { row in
                DimensionEntryRowView(session: session, row: row, focus: $focus)
                    .deleteDisabled(row.isWanted)
            }
            // The dimensions come first, so a row's place is its dimension's.
            .onDelete { session.removeDimensions(at: $0) }
            Button { controller.entry = .typed(nil) } label: {
                Label { Text("Enter a Size", tableName: "Create", comment: "Camera panel: types another measurement") } icon: {
                    Image(systemName: "plus")
                }
            }
        } header: {
            Text("Dimensions", tableName: "Create", comment: "Camera panel: the sizes' section")
        } footer: {
            Text("Each number shows where it came from. Your own measurements take priority over the camera’s.", tableName: "Create",
                 comment: "Camera panel: how sizes are ranked")
        }
    }

    // MARK: Photos

    private var photos: some View {
        Section {
            if session.record.photos.isEmpty && session.record.objectCaptureImages == nil {
                Text("No photos yet.", tableName: "Create", comment: "Camera panel: no photos").foregroundStyle(.secondary)
            }
            if !session.record.photos.isEmpty {
                PhotoGrid(urls: session.photoURLs)
            }
            if session.record.objectCaptureImages != nil {
                Label { Text("Object Capture images saved", tableName: "Create", comment: "Camera panel: a walk-around was saved") } icon: {
                    Image(systemName: "rotate.3d")
                }
            }
        } header: {
            Text("Photos", tableName: "Create", comment: "Camera panel: the photos' section")
        }
    }
}
