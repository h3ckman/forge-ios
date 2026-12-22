// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ProjectFormat
import ProjectStore
import Sampo3DFormats
import Sampo3DGeometry
import SwiftUI

/// Make a model from a scan (forge `docs/scanning.md`): build it on the device (or ask the
/// Mac), then choose a flat base and a size, and "Use this model" saves the project and puts
/// the model on the Workspace plate. The side view shows the scan with the cut line; the
/// form says what repair did and whether the result is watertight.
struct ScanModelView: View {
    @Bindable var session: ScanModelSession
    /// Called with what was saved; the caller opens the Workspace.
    let onUse: (ScanModelSession.Saved) -> Void
    let onClose: () -> Void
    /// Closes this and starts a guided Object Capture; nil where the device can't.
    var onWalkAround: (() -> Void)?
    /// Closes this to add photos to the capture: from the camera, Photos or Files.
    var onAddPhotos: ((ScanReview.PhotoSource) -> Void)?

    @State private var layout: WorkspaceLayout = .compact
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var typedSize = ""
    @State private var verticalSizeIsCompact = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(isReviewing ? "Review" : "Make a model")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .environment(\.workspaceLayout, layout)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            layout = WorkspaceLayout(width: size.width)
            verticalSizeIsCompact = WorkspaceLayout.isCompactHeight(size.height)
        }
        .alert("Couldn’t save the model", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder private var content: some View {
        switch session.phase {
        case .start(let onDevice):
            ReviewStart(session: session, onDevice: onDevice, onBuild: { session.reconstruct() }, onAskMac: askMac,
                        onNext: { _ in
                            session.capture.coveragePrompt = session.review.anotherPassPrompt
                            onClose()
                        },
                        onAddPhotos: onAddPhotos)
        case .reconstructing(let fraction, let stage, let remaining):
            VStack(spacing: 16) {
                ProgressView(value: fraction) {
                    Text(ScanModelSession.stageText(stage))
                } currentValueLabel: {
                    if let remaining, remaining > 0 {
                        Text("About \(Duration.seconds(remaining).formatted(.units(allowed: [.minutes, .seconds], width: .wide, maximumUnitCount: 1))) left")
                    } else {
                        Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                    }
                }
                .frame(maxWidth: 420)
                Text("You can leave Thingforge; it keeps building and shows its progress.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Stop", systemImage: "xmark", role: .cancel) { session.cancel() }
                    .actionButton(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .preparing:
            ProgressView("Making it printable…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn’t build the model", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                if session.lastFailure == .processingFailed, session.source != .objectCapture, let onWalkAround {
                    Button("Walk around instead", systemImage: "rotate.3d", action: onWalkAround)
                        .actionButton(.primary)
                } else {
                    Button("Try again") { session.reconstruct() }
                        .actionButton(.primary)
                }
                Button(session.macRequested ? "Mac asked to build it" : "Ask my Mac instead", action: askMac)
                    .disabled(session.macRequested)
            }
        case .ready:
            ready
        }
    }

    @ViewBuilder private var ready: some View {
        let sideBySide = layout == .expanded || layout == .large || verticalSizeIsCompact
        if sideBySide {
            HStack(spacing: 0) {
                profile.padding()
                Divider()
                ScanChoicesForm(session: session, typedSize: $typedSize, onAskMac: askMac)
                    .frame(width: layout == .large ? 420 : 360)
            }
        } else {
            VStack(spacing: 0) {
                profile
                    .frame(height: layout == .medium ? 320 : 240)
                    .padding()
                ScanChoicesForm(session: session, typedSize: $typedSize, onAskMac: askMac)
            }
        }
    }

    @ViewBuilder private var profile: some View {
        if let profile = session.profile {
            ScanProfile(outline: profile, flatBase: session.flatBase, cutHeight: session.cutHeight)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark") {
                if case .reconstructing = session.phase { session.cancel() }
                onClose()
            }
        }
        if isReviewing {
            ToolbarItem(placement: .primaryAction) {
                Menu("More", systemImage: "ellipsis") {
                    Button(session.macRequested ? "Mac Asked for Full Detail" : "Ask My Mac for Full Detail", systemImage: "desktopcomputer", action: askMac)
                        .disabled(session.macRequested)
                    if session.source == .photos, let onWalkAround {
                        Button("Walk Around Instead", systemImage: "rotate.3d", action: onWalkAround)
                    }
                }
            }
        }
        if session.phase == .ready {
            ToolbarItem(placement: .confirmationAction) {
                Button("Use this model", action: use)
                    .buttonStyle(.glassProminent)
                    .disabled(isSaving || session.result == nil)
            }
        }
    }

    private var isReviewing: Bool {
        if case .start = session.phase { return true }
        return false
    }

    private func use() {
        isSaving = true
        let location = ProjectsStore.shared.saveLocation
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

/// The review before building (create-camera plan E7): the cameras placed around the object
/// once the poses pass has run (by itself on opening, where the device can), the checklist,
/// then build on the device, or by the Mac (D-19) when this device can't. Every prompt is a
/// suggestion; building is never blocked.
private struct ReviewStart: View {
    @Bindable var session: ScanModelSession
    let onDevice: Bool
    let onBuild: () -> Void
    let onAskMac: () -> Void
    let onNext: (ScanReview.Next) -> Void
    let onAddPhotos: ((ScanReview.PhotoSource) -> Void)?

    var body: some View {
        ScanReviewLayout {
            stage
        } panel: {
            ScanReviewPanel(
                review: session.review, isCheckingCoverage: session.isCheckingCoverage, notes: notes,
                footer: onDevice
                    ? "Making a model takes a few minutes, on this device."
                    : "This device can’t build models. Thingforge’s Mac helper builds it at full detail once the project syncs.",
                primaryTitle: onDevice ? "Make a Model" : (session.macRequested ? "Mac Asked to Build It" : "Ask My Mac to Build It"),
                primaryDisabled: !onDevice && session.macRequested,
                onMakeModel: onDevice ? onBuild : onAskMac,
                onNext: onNext,
                onAddPhotos: onAddPhotos)
        }
        .task { await session.reviewAppeared() }
    }

    @ViewBuilder private var stage: some View {
        ZStack(alignment: .top) {
            if !session.cameras.isEmpty {
                PlacedCamerasView(cameras: session.cameras, center: session.camerasCenter)
                    .padding(24)
            } else if session.isCheckingCoverage {
                ProgressView("Placing the cameras…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: session.source == .photos ? "photo.stack" : "rotate.3d")
                    .font(.system(size: 56))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            ScanReviewCaption(
                text: session.cameras.isEmpty
                    ? Text("^[\(session.imageCount) photo](inflect: true)")
                    : Text("^[\(session.cameras.count) photo](inflect: true), placed where they were taken"),
                systemImage: "camera")
                .padding(.top, 12)
        }
    }

    private var notes: [String] {
        var notes: [String] = []
        if case .tooFew(let missing) = PhotoRecommendation.level(for: session.imageCount) {
            notes.append(String(localized: "^[\(missing) more photo](inflect: true) would help a first try: Apple suggests 20 to 200, each overlapping its neighbours."))
        }
        if session.capture.importedPhotos > 0 {
            notes.append(String(localized: "Added photos work only if they’re all of this one object, taken all round it."))
        }
        if session.exceedsDeviceImageLimit, let limit = Reconstruction.maximumImageCount {
            notes.append(String(localized: "This device builds from up to \(limit) photos; the rest are left out. Your Mac uses them all."))
        }
        if let note = session.coverageNote { notes.append(note) }
        if !onDevice, session.coverage == nil {
            notes.append(String(localized: "This device can’t place the cameras; the Mac checks when it builds."))
        }
        return notes
    }
}

/// Words for the coverage prompts.
enum CoverageText {
    static func prompt(_ gap: PhotoCoverage.Gap) -> LocalizedStringKey {
        switch gap.side {
        case .front: "Take ^[\(gap.missing) more](inflect: true) from the front"
        case .frontLeft: "Take ^[\(gap.missing) more](inflect: true) from the front left"
        case .left: "Take ^[\(gap.missing) more](inflect: true) from the left"
        case .backLeft: "Take ^[\(gap.missing) more](inflect: true) from the back left"
        case .back: "Take ^[\(gap.missing) more](inflect: true) from the back"
        case .backRight: "Take ^[\(gap.missing) more](inflect: true) from the back right"
        case .right: "Take ^[\(gap.missing) more](inflect: true) from the right"
        case .frontRight: "Take ^[\(gap.missing) more](inflect: true) from the front right"
        case .top: "Take ^[\(gap.missing) more](inflect: true) from above"
        }
    }
}

/// Eight sides around the object seen from above (the first photo at the bottom, "front"),
/// each filled by how well it's covered, and the top in the middle. Grey until anything is
/// known.
struct CoverageRing: View {
    let fills: [PhotoCoverage.Side: Double]
    var isChecked = true

    init(coverage: PhotoCoverage) {
        fills = Dictionary(uniqueKeysWithValues: PhotoCoverage.Side.allCases.map { ($0, coverage.fill($0)) })
    }

    init(review: ScanReview) {
        fills = Dictionary(uniqueKeysWithValues: PhotoCoverage.Side.allCases.map { ($0, review.fill($0)) })
        isChecked = review.isChecked
    }

    private func fill(_ side: PhotoCoverage.Side) -> Double { fills[side] ?? 0 }
    private var thin: [PhotoCoverage.Side] { PhotoCoverage.Side.allCases.filter { fill($0) < 1 } }

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2, inner = outer * 0.55
            for side in PhotoCoverage.Side.allCases where side != .top {
                // Front at the bottom, as if standing where the first photo was taken: its
                // left is on the left (angles run clockwise on screen).
                let mid = Angle.degrees(90 + Double(side.rawValue) * 45)
                var wedge = Path()
                wedge.addArc(center: center, radius: outer, startAngle: mid - .degrees(21), endAngle: mid + .degrees(21), clockwise: false)
                wedge.addArc(center: center, radius: inner, startAngle: mid + .degrees(21), endAngle: mid - .degrees(21), clockwise: true)
                wedge.closeSubpath()
                context.fill(wedge, with: .color(color(side)))
            }
            let dot = Path(ellipseIn: CGRect(x: center.x - inner * 0.6, y: center.y - inner * 0.6, width: inner * 1.2, height: inner * 1.2))
            context.fill(dot, with: .color(color(.top)))
        }
        .accessibilityElement()
        .accessibilityLabel("Coverage")
        .accessibilityValue(!isChecked ? Text("Not checked yet")
                            : thin.isEmpty ? Text("Every side covered")
                            : Text("Thin: \(thin.map { String(localized: CoverageText.resource($0)) }.formatted(.list(type: .and)))"))
    }

    private func color(_ side: PhotoCoverage.Side) -> Color {
        isChecked ? Self.color(fill(side)) : .secondary.opacity(0.3)
    }

    static func color(_ fill: Double) -> Color {
        fill >= 1 ? .green : .orange.opacity(0.3 + 0.7 * fill)
    }
}

extension CoverageText {
    static func resource(_ side: PhotoCoverage.Side) -> LocalizedStringResource {
        switch side {
        case .front: "the front"
        case .frontLeft: "the front left"
        case .left: "the left"
        case .backLeft: "the back left"
        case .back: "the back"
        case .backRight: "the back right"
        case .right: "the right"
        case .frontRight: "the front right"
        case .top: "above"
        }
    }
}

/// The base, the size, what repair did, and the Mac.
struct ScanChoicesForm: View {
    @Bindable var session: ScanModelSession
    @Binding var typedSize: String
    let onAskMac: () -> Void

    var body: some View {
        Form {
            Section {
                Toggle("Flat base", isOn: $session.flatBase)
                if session.flatBase {
                    LabeledContent("Cut") {
                        Text("\(session.cutHeight, format: .number.precision(.fractionLength(1))) mm up")
                            .monospacedDigit()
                    }
                    Slider(value: $session.cutHeight, in: 0...max(session.maximumCutHeight, 0.1)) {
                        Text("Cut height")
                    }
                    if abs(session.cutHeight - session.suggestedCutHeight) > 0.05 {
                        Button("Back to the suggestion") { session.cutHeight = session.suggestedCutHeight }
                    }
                }
            } header: {
                Text("Base")
            } footer: {
                Text("Cuts away the bottom and closes it flat, so the model sits on the bed. Thingforge suggests the lowest flat area.")
            }

            Section {
                Picker("Match", selection: $session.sizeTarget) {
                    Text("As scanned").tag(ScanModelSession.SizeTarget.asScanned)
                    ForEach(session.dimensions) { d in
                        if let best = d.best {
                            Text("\(d.label): \(best.valueMM, format: .number.precision(.fractionLength(0...1))) mm")
                                .tag(ScanModelSession.SizeTarget.dimension(d.id))
                        }
                    }
                    if case .typed(let mm) = session.sizeTarget {
                        Text("Typed: \(mm, format: .number.precision(.fractionLength(0...2))) mm").tag(session.sizeTarget)
                    }
                }
                HStack {
                    TextField("Type a size", text: $typedSize)
                        .keyboardType(.decimalPad)
                        .onSubmit(applyTyped)
                    Text("mm").foregroundStyle(.secondary)
                    Button("Use", action: applyTyped)
                        .disabled(Double(typedSize.replacingOccurrences(of: ",", with: ".")) == nil)
                }
                if session.sizeTarget != .asScanned {
                    Picker("Along", selection: $session.sizeAxis) {
                        Text("Width").tag(MeshAxis.x)
                        Text("Depth").tag(MeshAxis.y)
                        Text("Height").tag(MeshAxis.z)
                    }
                    .pickerStyle(.segmented)
                }
                if let size = session.result?.size {
                    LabeledContent("Size") {
                        Text("\(size.x, format: .number.precision(.fractionLength(1))) × \(size.y, format: .number.precision(.fractionLength(1))) × \(size.z, format: .number.precision(.fractionLength(1))) mm")
                            .monospacedDigit()
                    }
                }
            } header: {
                Text("Size")
            } footer: {
                Text(session.unitsStated
                     ? "Object Capture scans come out at real size from LiDAR; match a measured dimension to be sure. Scaling keeps the proportions."
                     : "The file didn’t say its units, so Thingforge read it as meters. Match a measured dimension to be sure.")
            }

            Section("Mesh") {
                if let result = session.result {
                    LabeledContent("Triangles", value: result.triangleCount.formatted())
                }
                if let health = session.resultHealth {
                    if health.isWatertight {
                        Label("Watertight, ready to slice", systemImage: "checkmark.seal")
                            .foregroundStyle(.green)
                    } else {
                        Label("\(health.boundaryEdges + health.nonManifoldEdges) open or doubled edges left; the slicer will try to close them", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
                if let report = session.scan?.repairReport {
                    if report.filledHoles > 0 { Text("Closed ^[\(report.filledHoles) hole](inflect: true)") }
                    if report.removedComponents > 0 { Text("Removed ^[\(report.removedComponents) floating bit](inflect: true)") }
                    if report.flippedFaces > 0 { Text("Turned ^[\(report.flippedFaces) face](inflect: true) the right way") }
                }
            }

            Section {
                Button(session.macRequested ? "Mac asked for full detail" : "Ask my Mac for full detail", systemImage: "desktopcomputer", action: onAskMac)
                    .disabled(session.macRequested)
            } footer: {
                Text("This device builds at reduced detail. Your Mac can rebuild the same capture with far more triangles once the project syncs; the steps here apply to it again.")
            }
        }
    }

    private func applyTyped() {
        guard let mm = Double(typedSize.replacingOccurrences(of: ",", with: ".")), mm > 0 else { return }
        session.sizeTarget = .typed(mm)
    }
}

/// The scan from the front (X across, Z up) with the base cut: what's below the line goes.
struct ScanProfile: View {
    /// A mesh seen from the front: its triangles flattened onto X and Z, and its bounds.
    struct Outline: Sendable {
        let path: Path
        let min: SIMD3<Float>
        let max: SIMD3<Float>
    }

    let outline: Outline
    let flatBase: Bool
    let cutHeight: Double

    var body: some View {
        Canvas { context, size in
            let (low, high) = (SIMD3<Double>(outline.min), SIMD3<Double>(outline.max))
            let w = max(high.x - low.x, 1), h = max(high.z - low.z, 1)
            let scale = min(size.width / w, size.height / h) * 0.9
            let offsetX = (size.width - w * scale) / 2, offsetY = (size.height - h * scale) / 2
            let transform = CGAffineTransform(translationX: offsetX, y: size.height - offsetY)
                .scaledBy(x: scale, y: -scale)
                .translatedBy(x: -low.x, y: -low.z)
            context.fill(outline.path.applying(transform), with: .color(.secondary.opacity(0.55)))
            if flatBase {
                let y = size.height - offsetY - cutHeight * scale
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: size.height - y)), with: .color(.red.opacity(0.15)))
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(.red), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
        .background(.fill.quaternary, in: .rect(cornerRadius: 16))
        .accessibilityElement()
        .accessibilityLabel("Side view of the scan")
        .accessibilityValue(flatBase ? Text("Base cut \(cutHeight, format: .number.precision(.fractionLength(1))) millimeters up") : Text("No base cut"))
    }

    /// Every triangle seen from the front, at most about 40,000 of them: enough for the shape.
    /// Each is wound the same way on screen, so front and back faces add up instead of
    /// cancelling under the non-zero fill. Nil for a mesh with no triangles.
    nonisolated static func outline(of mesh: ViewportMesh) -> Outline? {
        guard let bounds = mesh.bounds else { return nil }
        var path = Path()
        let step = max(1, mesh.triangleCount / 40_000)
        var t = 0
        for part in mesh.parts {
            for i in stride(from: 0, to: part.indices.count - 2, by: 3) {
                defer { t += 1 }
                guard t % step == 0 else { continue }
                let (a, b, c) = (part.positions[Int(part.indices[i])], part.positions[Int(part.indices[i + 1])],
                                 part.positions[Int(part.indices[i + 2])])
                let turn = (b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)
                guard turn != 0 else { continue }
                let (p, q) = turn > 0 ? (b, c) : (c, b)
                path.move(to: CGPoint(x: CGFloat(a.x), y: CGFloat(a.z)))
                path.addLine(to: CGPoint(x: CGFloat(p.x), y: CGFloat(p.z)))
                path.addLine(to: CGPoint(x: CGFloat(q.x), y: CGFloat(q.z)))
                path.closeSubpath()
            }
        }
        return Outline(path: path, min: bounds.min, max: bounds.max)
    }
}
