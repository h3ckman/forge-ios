// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// Create's tab root (forge D-45; `scene.shell`'s Create page): the camera first, as one card
/// with Measure a Part and Scan an Object; the Generators shelf, led by Describe It and Make a
/// Part; Start From, for a plate; and Continue, with the draft in progress and the kept plates.
/// A generator's editor is a full-screen cover, opened from the shelf or the typing page
/// (`openGenerator`); its Make puts the part on a new plate once the cover has gone.
/// The camera is a full-screen cover that zooms out of the button that opened it; the typing
/// page and the kept plates are pages in the tab's stack. One draft (`CreateFlow`) is shared by
/// all of them. Nothing here needs a printer, a projects folder or the camera (D-36).
struct CreateHomeView: View {
    let keptPlates: KeptPlates
    /// The Settings button; nil in previews.
    var showingSettings: Binding<Bool>?
    @State private var flow: CreateFlow
    @State private var showsDescribeIt = false
    /// Describe It closed by its Make It: Suggest Values runs once it has gone.
    @State private var suggestsAfterDescribe = false
    @State private var showsSaved = false
    @State private var showsError = false
    @Namespace private var zoom
    @State private var scanFlow = ScanFlowState()
    /// Build Model's Add Photos from the home: the camera opens on Scan, at Photos or Files.
    @State private var photosOnArrival: ScanReview.PhotoSource?
    @Environment(AppRouter.self) private var router
    @AppStorage(Preferences.opensCreateOnCamera) private var opensCamera = false
    @Environment(\.aiServices) private var ai
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(ProjectsStore.self) private var projects
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    init(keptPlates: KeptPlates, showingSettings: Binding<Bool>? = nil, flow: CreateFlow = CreateFlow()) {
        self.keptPlates = keptPlates
        self.showingSettings = showingSettings
        _flow = State(initialValue: flow)
    }

    private var margin: CGFloat { layout == .compact ? Tokens.Spacing.l : Tokens.Spacing.xl }
    private var aiIsOn: Bool { (ai?.tier ?? .none) != .none }

    var body: some View {
        NavigationStack(path: $flow.path) {
            home
                .navigationTitle(Text("Create", tableName: "Create", comment: "Create's home: the title"))
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    if let showingSettings {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Settings", systemImage: "gearshape") { showingSettings.wrappedValue = true }
                                .accessibilityIdentifier("create.settings")
                        }
                    }
                }
                .navigationDestination(for: CreateRoute.self) { route in
                    switch route {
                    case .typing:
                        // Another draft gets a page of its own: a field never keeps the last one's text.
                        TypingFormView().id(ObjectIdentifier(flow.session))
                    case .plates: CreatePlatesListView(keptPlates: keptPlates)
                    }
                }
        }
        .environment(flow)
        .environment(\.openGenerator, OpenGeneratorAction { id, session in flow.openGenerator(id, session: session) })
        .fullScreenCover(item: $flow.generator, onDismiss: { flow.coverDismissed(with: openWorkspace) }) { editor in
            GeneratorEditorView(model: editor) { result in
                try await flow.makeGenerated(result, by: editor, to: projects.saveLocation, openWorkspace: openWorkspace)
            }
        }
        .sheet(isPresented: $showsDescribeIt, onDismiss: describeItDismissed) {
            DescribeItSheetView(session: flow.session, providerName: ai?.provider?.label.name, onConfirm: describeItConfirmed)
        }
        .sheet(isPresented: $flow.showsSuggestion, onDismiss: { flow.assistant.cancel() }) {
            TemplateSuggestionSheet(assistant: flow.assistant, onApply: { flow.apply($0, from: $1) }, onRetry: { flow.suggestTemplate(ai: ai) })
                .presentationDetents([.medium, .large])
        }
        .localModelPrompt($flow.localModelPrompt, ai: ai, onContinue: { flow.suggestWithCurrentModel(ai: ai) })
        .onChange(of: flow.savedProject) { _, project in showsSaved = project != nil }
        .onChange(of: showsSaved) { _, shown in if !shown { flow.savedProject = nil } }
        .alert(Text("Saved to Library", tableName: "Create", comment: "Create: a draft or a scan was saved"),
               isPresented: $showsSaved, presenting: flow.savedProject) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Create: closes the alert") }
        } message: { project in
            Text("Saved as “\(project)”. The next draft starts fresh.", tableName: "Create", comment: "Create: where the draft was saved")
        }
        .onChange(of: flow.errorMessage) { _, message in showsError = message != nil }
        .onChange(of: showsError) { _, shown in if !shown { flow.errorMessage = nil } }
        .alert(Text("Couldn’t save", tableName: "Create", comment: "Create: saving or making failed"),
               isPresented: $showsError, presenting: flow.errorMessage) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Create: closes the alert") }
        } message: { message in
            Text(verbatim: message)
        }
        .onChange(of: ai?.tier, initial: true) { _, tier in
            if let tier { flow.session.tier = tier }
        }
        .fullScreenCover(item: $flow.camera, onDismiss: { flow.coverDismissed(with: openWorkspace) }) { request in
            camera(request)
        }
        // Build Model from the typing page's Make It on a scan, with its Walk Around and Add Photos (C2).
        .scanFlow(state: scanFlow, session: flow.session, building: $flow.scanToBuild,
                  onUse: { flow.useScannedModel($0, with: openWorkspace) },
                  onAddPhotos: { source in
                      photosOnArrival = source
                      flow.openCamera(.scan, zoomSource: nil)
                  },
                  onIdle: { flow.coverDismissed(with: openWorkspace) })
        // The Action button's Open the Camera (OpenCameraIntent), and forge://create/camera.
        .onChange(of: router.createCamera, initial: true) { _, goal in
            guard let goal else { return }
            router.createCamera = nil
            guard flow.camera == nil else { return }
            var arrival = Transaction()
            arrival.disablesAnimations = true
            withTransaction(arrival) { flow.openCamera(goal == .scan ? .scan : .part, zoomSource: nil) }
        }
        .onAppear {
            var arrival = Transaction()
            arrival.disablesAnimations = true
            withTransaction(arrival) { flow.openCameraOnArrival(settingIsOn: opensCamera) }
        }
    }

    // MARK: The home

    private var home: some View {
        let twoColumns = sizeClass == .regular && !typeSize.isAccessibilitySize
        let top = twoColumns
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xxl))
        return ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                top {
                    CameraHeroCardView(zoom: zoom,
                                       measure: { flow.openCamera(.part, zoomSource: CreateCameraRequest.partSource) },
                                       scan: { flow.openCamera(.scan, zoomSource: CreateCameraRequest.scanSource) })
                        .padding(.horizontal, margin)
                        .frame(maxWidth: .infinity)
                    GeneratorShelfView(aiIsOn: aiIsOn, columns: twoColumns ? 3 : 2, margin: margin, session: flow.session,
                                       describeIt: { showsDescribeIt = true }, makeAPart: { flow.makeAPart() })
                        .frame(maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    SectionHeader(Text("Start From", tableName: "Create", comment: "Create's home: the plate section"))
                    CreateStartFromView(newPlate: { flow.newPlate(with: openWorkspace, zoomSource: $0) },
                                        importModel: { flow.importModel(with: openWorkspace, zoomSource: $0) },
                                        testCube: { flow.testCube(with: openWorkspace, zoomSource: $0) })
                }
                .padding(.horizontal, margin)
                if CreateContinueView.isShown(session: flow.session, keptPlates: keptPlates) {
                    CreateContinueView(session: flow.session, keptPlates: keptPlates,
                                       openDraft: { flow.showTyping() }, seeAllPlates: { flow.path = [.plates] })
                        .padding(.horizontal, margin)
                }
            }
        }
        .contentMargins(.vertical, Tokens.Spacing.l, for: .scrollContent)
        .background(Backdrop.groupedBackground)
    }

    // MARK: Describe It

    private func describeItConfirmed(_ text: String) {
        suggestsAfterDescribe = true
        showsDescribeIt = false
        flow.describe(text)
    }

    /// Suggest Values, with the local model's offer, once the sheet has gone.
    private func describeItDismissed() {
        guard suggestsAfterDescribe else { return }
        suggestsAfterDescribe = false
        if flow.canSuggest(ai: ai) { flow.suggestTemplate(ai: ai) }
    }

    // MARK: The camera and the scan's covers

    /// The camera cover (C2), on the flow's draft, zooming out of the button that opened it;
    /// plates it opens wait for the cover to go.
    @ViewBuilder private func camera(_ request: CreateCameraRequest) -> some View {
        let cover = CameraScreenView(session: flow.session, photosOnArrival: photosOnArrival)
            .environment(flow)
            .environment(\.openWorkspace, OpenWorkspaceAction { flow.openPlate($0, with: openWorkspace) })
            .onAppear { photosOnArrival = nil }
        if let source = request.zoomSource {
            cover.zoomTransition(from: source, in: zoom)
        } else {
            cover
        }
    }
}
