// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import MeshKit
import ProjectFormat
import ProjectStore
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

    @State private var layout: WorkspaceLayout = .compact
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var typedSize = ""
    @State private var verticalSizeIsCompact = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Make a model")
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
            StartPanel(onDevice: onDevice, macRequested: session.macRequested, photos: session.source == .photos,
                       onBuild: { session.reconstruct() }, onAskMac: askMac)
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
                Text("You can leave Forge; it keeps building and shows its progress.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Stop", systemImage: "xmark", role: .cancel) { session.cancel() }
                    .buttonStyle(.bordered)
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
                Button("Try again") { session.reconstruct() }
                Button("Ask my Mac instead", action: askMac)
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
            ScanProfile(silhouette: profile.path, bounds: profile.bounds, flatBase: session.flatBase, cutHeight: session.cutHeight)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark") {
                session.cancel()
                onClose()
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

    private func use() {
        isSaving = true
        let location = ProjectLocationBookmark().resolve().map(ProjectLocation.chosenFolder) ?? .onThisDevice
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

/// Before building: on the device, or by the Mac (D-19) when this device can't.
private struct StartPanel: View {
    let onDevice: Bool
    let macRequested: Bool
    let photos: Bool
    let onBuild: () -> Void
    let onAskMac: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(onDevice ? "Build the model" : "Your Mac builds this one", systemImage: "cube.transparent")
        } description: {
            if onDevice {
                Text(photos
                     ? "Forge turns the photos into a model on this device, at the detail it supports. It takes a few minutes; for finer detail, your Mac can build it later."
                     : "Forge turns the scan into a model on this device, at the detail it supports. It takes a few minutes; for finer detail, your Mac can build it later.")
            } else {
                Text("This device can’t build models from photos. Save the capture and Forge’s Mac helper builds it at full detail once the project syncs.")
            }
        } actions: {
            if onDevice {
                Button("Build on this device", systemImage: "hammer", action: onBuild)
                    .buttonStyle(.glassProminent)
            }
            Button(macRequested ? "Mac asked" : "Ask my Mac for full detail", systemImage: "desktopcomputer", action: onAskMac)
                .disabled(macRequested)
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
                Text("Cuts away the bottom and closes it flat, so the model sits on the bed. Forge suggests the lowest flat area.")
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
                if let size = session.result?.bounds.size {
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
                     : "The file didn’t say its units, so Forge read it as meters. Match a measured dimension to be sure.")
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
    let silhouette: Path
    let bounds: Bounds
    let flatBase: Bool
    let cutHeight: Double

    var body: some View {
        Canvas { context, size in
            guard !bounds.isEmpty else { return }
            let w = max(bounds.size.x, 1), h = max(bounds.size.z, 1)
            let scale = min(size.width / w, size.height / h) * 0.9
            let offsetX = (size.width - w * scale) / 2, offsetY = (size.height - h * scale) / 2
            let transform = CGAffineTransform(translationX: offsetX, y: size.height - offsetY)
                .scaledBy(x: scale, y: -scale)
                .translatedBy(x: -bounds.min.x, y: -bounds.min.z)
            context.fill(silhouette.applying(transform), with: .color(.secondary.opacity(0.55)))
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
    /// cancelling under the non-zero fill.
    nonisolated static func silhouette(of mesh: Mesh) -> (path: Path, bounds: Bounds) {
        var path = Path()
        let step = max(1, mesh.faces.count / 40_000)
        for i in stride(from: 0, to: mesh.faces.count, by: step) {
            let (a, b, c) = mesh.corners(mesh.faces[i])
            let turn = (b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)
            guard turn != 0 else { continue }
            let (p, q) = turn > 0 ? (b, c) : (c, b)
            path.move(to: CGPoint(x: a.x, y: a.z))
            path.addLine(to: CGPoint(x: p.x, y: p.z))
            path.addLine(to: CGPoint(x: q.x, y: q.z))
            path.closeSubpath()
        }
        return (path, mesh.bounds)
    }
}
