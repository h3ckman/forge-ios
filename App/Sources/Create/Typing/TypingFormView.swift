// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// The typing page, pushed in Create's stack: what to make first, then what it's made as, the
/// dimensions that matter (each typed in place with where its number came from), Suggest Values
/// while AI is on, the photos, and Make It and Save Draft in the bar at the bottom. It follows
/// the system appearance and asks for no camera (D-36); Camera opens it keeping everything. One
/// column at a readable width everywhere, as Settings keeps on iPad: two columns of fields
/// broke the keyboard's order.
struct TypingFormView: View {
    @Environment(CreateFlow.self) private var flow
    @Environment(\.aiServices) private var ai
    @Environment(ProjectsStore.self) private var projects
    @Environment(\.openWorkspace) private var openWorkspace
    @FocusState private var focus: TypingField?
    @State private var picked = DescriptionStarter.allCases.map { _ in false }
    @State private var width: CGFloat = 0

    /// The form's widest, centered beyond it.
    static let readableWidth: CGFloat = 700

    /// Centers the form on a wide window; nil keeps the grouped form's own inset, which a zero
    /// margin would take away.
    private var readableMargin: CGFloat? { width > Self.readableWidth ? (width - Self.readableWidth) / 2 : nil }

    var body: some View {
        @Bindable var session = flow.session
        Form {
            describe(session)
            if session.goal == .part, showsDimensions { PartPickerView(session: session) }
            if showsDimensions {
                dimensions
                suggestions(session)
            }
            if !session.record.photos.isEmpty {
                Section {
                    PhotoGrid(urls: session.photoURLs)
                } header: {
                    Text("Photos", tableName: "Create", comment: "Typing page: the draft's photos")
                }
            }
        }
        // Another draft gets fields of its own, at once: a list that takes a row away while its
        // field has the keyboard stops the app.
        .id(ObjectIdentifier(session))
        // Back takes the page away before the field lets go of its number. The page does this, not
        // a row, since rows also go when they scroll out of view.
        .onDisappear { session.commitSizeBeingTyped() }
        .disabled(flow.isBusy)
        .formStyle(.grouped)
        .contentMargins(.horizontal, readableMargin, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .scrollDismissesKeyboard(.interactively)
        .stickyBar(.bottom) {
            TypingActionsView(session: session, isSaving: flow.isSaving, isMaking: flow.isMaking,
                              onMakeIt: flow.canBuild ? { Task { await flow.makeIt(to: projects.saveLocation, openWorkspace: openWorkspace) } } : nil,
                              onSave: { Task { await flow.save(to: projects.saveLocation) } })
                .frame(maxWidth: Self.readableWidth)
        }
        .navigationTitle(title)
        .navigationSubtitle(subtitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { flow.openCamera(session.goal, zoomSource: nil) } label: {
                    Label { Text("Camera", tableName: "Create", comment: "Typing page: opens the camera, keeping the draft") } icon: {
                        Image(systemName: "camera")
                    }
                }
                .labelStyle(.titleAndIcon)
                .disabled(flow.isBusy)
                .accessibilityHint(Text("Opens the camera, keeping what you typed", tableName: "Create", comment: "Typing page: Camera's hint"))
                .accessibilityIdentifier("create.typing.camera")
            }
            ToolbarItem(placement: .topBarTrailing) { addMenu }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button { focus = nil } label: { Text("Done", tableName: "Create", comment: "Typing page: puts the keyboard away") }
            }
        }
        .onChange(of: picked) { _, picked in
            guard let index = picked.firstIndex(of: true) else { return }
            let starter = DescriptionStarter.allCases[index]
            flow.session.description = starter.text
            self.picked = DescriptionStarter.allCases.map { _ in false }
            focus = .description
        }
    }

    // MARK: What to make

    private func describe(_ session: CaptureSession) -> some View {
        @Bindable var session = session
        return Section {
            TextField(text: $session.description, prompt: prompt, axis: .vertical) {
                Text("Description", tableName: "Create", comment: "Typing page: the description field's name")
            }
            .lineLimit(3...8)
            .font(.title3.weight(.semibold))
            .focused($focus, equals: .description)
            .accessibilityIdentifier("create.typing.description")
            if session.description.isEmpty {
                FlowLayout {
                    ForEach(Array(DescriptionStarter.allCases.enumerated()), id: \.offset) { index, starter in
                        Toggle(isOn: $picked[index]) { Text(verbatim: starter.title) }
                            .toggleStyle(.chip)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Ways to start", tableName: "Create", comment: "Typing page: the starter chips"))
            }
        } footer: {
            Button { flow.openCamera(session.goal, zoomSource: nil) } label: {
                Label { Text("Measure it with the camera", tableName: "Create", comment: "Typing page: opens the camera to measure") } icon: {
                    Image(systemName: "camera")
                }
                .font(.subheadline)
            }
            .accessibilityHint(Text("Opens the camera, keeping what you typed", tableName: "Create", comment: "Typing page: Camera's hint"))
        }
    }

    private var prompt: Text {
        flow.session.goal == .scan
            ? Text("What are you scanning?", tableName: "Create", comment: "Typing page: the description's prompt for a scan")
            : Text("What do you want to make?", tableName: "Create", comment: "Typing page: the description's prompt for a part")
    }

    /// "New Part", else the description's first words.
    private var title: Text {
        let words = flow.session.description.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return Text("New Part", tableName: "Create", comment: "Typing page: the title before a description") }
        let first = words.prefix(4).joined(separator: " ")
        return Text(verbatim: words.count > 4 ? first + "…" : first)
    }

    /// Whose draft this is, when it's one saved in Library.
    private var subtitle: Text {
        flow.session.saved == nil
            ? Text(verbatim: "")
            : Text("From Library", tableName: "Create", comment: "Typing page: under the title of a draft continued from Library")
    }

    /// The dimensions appear once there's something to fit them to.
    private var showsDimensions: Bool {
        let session = flow.session
        return !session.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !session.record.dimensions.isEmpty
            || session.partShape != nil
    }

    // MARK: Dimensions That Matter

    private var dimensions: some View {
        let session = flow.session
        return Section {
            ForEach(session.sizeRows) { row in
                DimensionEntryRowView(session: session, row: row, focus: $focus)
            }
        } header: {
            Text("Dimensions That Matter", tableName: "Create", comment: "Typing page: the sizes section")
        } footer: {
            if !session.aiValuesToReview.isEmpty {
                Text("Keep or clear each suggested value; typed values always win.", tableName: "Create", comment: "Typing page: reviewing AI's values")
            }
        }
    }

    // MARK: AI

    @ViewBuilder private func suggestions(_ session: CaptureSession) -> some View {
        @Bindable var session = session
        if session.tier != .none {
            Section {
                if flow.canSuggest(ai: ai) {
                    Button { flow.suggestTemplate(ai: ai) } label: {
                        HStack(spacing: Tokens.Spacing.s) {
                            Label { Text("Suggest Values", tableName: "Create", comment: "Typing page: asks AI for the sizes") } icon: {
                                Image(systemName: "sparkles")
                            }
                            AIMark()
                        }
                    }
                    .accessibilityHint(Text("AI proposes values; you keep or clear each one", tableName: "Create", comment: "Typing page: Suggest Values' hint"))
                    .accessibilityIdentifier("create.typing.suggest")
                }
                AIAssistanceMenu(assistance: $session.aiAssistance, tier: session.tier)
            }
        }
    }

    // MARK: ＋

    /// A plate to start from, a model from Files, or the test cube, as today's ＋.
    private var addMenu: some View {
        Menu {
            Button { flow.newPlate(with: openWorkspace) } label: {
                Label { Text("New Plate", tableName: "Create", comment: "Typing page's ＋: an empty plate") } icon: { Image(systemName: "square.dashed") }
            }
            Button { flow.importModel(with: openWorkspace) } label: {
                Label { Text("Import a Model", tableName: "Create", comment: "Typing page's ＋: a model from Files") } icon: {
                    Image(systemName: "square.and.arrow.down")
                }
            }
            Button { flow.testCube(with: openWorkspace) } label: {
                Label { Text("Test Cube", tableName: "Create", comment: "Typing page's ＋: a plate with the test cube") } icon: { Image(systemName: "cube") }
            }
        } label: {
            Label { Text("Add", tableName: "Create", comment: "Typing page: the ＋ menu") } icon: { Image(systemName: "plus") }
        }
        .disabled(flow.isBusy)
        .accessibilityIdentifier("create.typing.add")
    }
}
