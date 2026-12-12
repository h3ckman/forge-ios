// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import PrinterKit

/// The checklist before a remote start (forge D-17), built from the connection's
/// capabilities (D-39). The checks follow the printer live: if it starts something else
/// while this is open, the start is blocked again. Only the Start button starts a print.
struct PreflightSheet: View {
    let store: PrinterStore
    let record: PrinterRecord?
    let filename: String
    let data: Data
    let requirements: PrintRequirements
    var onStarted: (UploadResult) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var confirmed: Set<PreflightCheck.ID> = []
    @State private var starting = false
    @State private var failure: String?
    @State private var frame = UUID()

    private var preflight: Preflight {
        store.preflight(machine: record?.machine, hardware: record?.hardware, requirements: requirements)
    }

    var body: some View {
        let preflight = preflight
        let clearance = preflight.clearance(confirmed: confirmed)
        Form {
            Section {
                LabeledContent("File", value: filename)
                LabeledContent {
                    Text(record?.name ?? PrinterConnectors.displayAddress(store.address))
                } label: {
                    Text("Printer")
                    if record != nil, !store.address.isEmpty {
                        Text(PrinterConnectors.displayAddress(store.address))
                    }
                }
            } footer: {
                Text("Check this is the printer in front of you. Only Start print starts it.")
            }

            Section {
                ForEach(preflight.checks) { check in
                    row(check)
                    if check.showsWebcam, let camera = store.preflightWebcam, let url = camera.snapshotURL {
                        webcam(camera, url)
                    }
                }
            } header: {
                Text("Checks")
            } footer: {
                if preflight.isBlocked {
                    Text("Fix what failed to start this print.")
                } else if clearance == nil {
                    Text("Tick each check once you've looked.")
                }
            }

            if let failure {
                Section {
                    Label {
                        Text(failure)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tokens.Color.Status.warning)
                    }
                }
            }
        }
        .navigationTitle("Before printing")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if starting {
                    ProgressView()
                } else {
                    Button("Start print") { if let clearance { start(clearance) } }
                        .disabled(clearance == nil)
                }
            }
        }
        .interactiveDismissDisabled(starting)
    }

    // MARK: Rows

    @ViewBuilder private func row(_ check: PreflightCheck) -> some View {
        switch check.outcome {
        case .passed:
            Label { CheckText(title: title(check.id), detail: nil) } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Tokens.Color.Status.success)
            }
        case .failed(let issue):
            Label { CheckText(title: title(check.id), detail: detail(issue)) } icon: {
                Image(systemName: "xmark.octagon.fill").foregroundStyle(Tokens.Color.Status.critical)
            }
        case .warning(let issue):
            Toggle(isOn: binding(check.id)) {
                Label { CheckText(title: title(check.id), detail: detail(issue) + " " + String(localized: "Tick to start anyway.")) } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tokens.Color.Status.warning)
                }
            }
        case .confirm:
            Toggle(isOn: binding(check.id)) {
                Label { CheckText(title: prompt(check.id), detail: hint(check.id)) } icon: {
                    Image(systemName: "hand.raised").foregroundStyle(.secondary)
                }
            }
        }
    }

    private func webcam(_ camera: Webcam, _ url: URL) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                        .rotationEffect(.degrees(Double(camera.rotation)))
                        .scaleEffect(x: camera.flipHorizontal ? -1 : 1, y: camera.flipVertical ? -1 : 1)
                case .failure:
                    Label("No picture from \(camera.name)", systemImage: "video.slash").foregroundStyle(.secondary)
                default:
                    ProgressView().frame(maxWidth: .infinity, minHeight: 120)
                }
            }
            .id(frame)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.m))
            .accessibilityLabel("Latest picture from \(camera.name)")
            Button("New picture", systemImage: "arrow.clockwise") { frame = UUID() }
                .font(.callout)
        }
    }

    private func binding(_ id: PreflightCheck.ID) -> Binding<Bool> {
        Binding(get: { confirmed.contains(id) }, set: { if $0 { confirmed.insert(id) } else { confirmed.remove(id) } })
    }

    // MARK: Text

    private func title(_ id: PreflightCheck.ID) -> String {
        switch id {
        case .printerReady: String(localized: "Printer ready")
        case .heatersIdle: String(localized: "Heaters off")
        case .bedClear: String(localized: "Bed clear")
        case .filamentLoaded: String(localized: "Filament loaded")
        case .nozzle: String(localized: "Nozzle")
        case .material: String(localized: "Material")
        case .bedSize: String(localized: "Bed size")
        case .printerHealth: String(localized: "Printer health")
        }
    }

    private func prompt(_ id: PreflightCheck.ID) -> String {
        switch id {
        case .bedClear: String(localized: "The bed is clear")
        case .filamentLoaded: String(localized: "Filament is loaded")
        default: title(id)
        }
    }

    private func hint(_ id: PreflightCheck.ID) -> String? {
        switch id {
        case .bedClear: store.preflightWebcam == nil
            ? String(localized: "Nothing on the bed from the last print.")
            : String(localized: "Check the latest picture: nothing on the bed from the last print.")
        case .filamentLoaded: requirements.material.map { String(localized: "This file needs \($0).") }
            ?? record?.hardware.loadedMaterial.map { String(localized: "Recorded as loaded: \($0).") }
        default: nil
        }
    }

    private func detail(_ issue: PreflightCheck.Issue) -> String {
        switch issue {
        case .notConnected: return String(localized: "Not connected to the printer.")
        case .firmware(let state): return state.message ?? String(localized: "The printer's firmware isn't ready.")
        case .firmwareUnknown: return String(localized: "The printer doesn't say whether it's ready.")
        case .busy(let state): return state == .paused
            ? String(localized: "A print is paused on the printer.")
            : String(localized: "The printer is printing something else.")
        case .heating(let ids): return String(localized: "Already heating: \(ids.map(heaterName).joined(separator: ", ")).")
        case .nozzleMismatch(let file, let fitted): return String(localized: "The file is for a \(file.formatted()) mm nozzle; the printer has \(fitted.formatted()) mm. Re-slice, or update the printer in Settings › Printers.")
        case .nozzleUnrecorded(let file): return String(localized: "The file is for a \(file.formatted()) mm nozzle; no nozzle is recorded for this printer.")
        case .materialMismatch(let file, let loaded): return String(localized: "The file is for \(file); \(loaded) is loaded.")
        case .materialUnrecorded(let file): return String(localized: "The file is for \(file); nothing is recorded as loaded.")
        case .bedTooSmall(let width, let depth, let printer): return String(localized: "The file was sliced for a \(width.formatted()) × \(depth.formatted()) mm bed; this printer's is \(printer.x.formatted()) × \(printer.y.formatted()) mm.")
        case .health(let concerns): return concerns.map(DoctorText.concern).joined(separator: " ")
        }
    }

    private func heaterName(_ id: Heater.ID) -> String {
        switch store.snapshot.heater(id)?.role {
        case .nozzle: String(localized: "hotend")
        case .bed: String(localized: "bed")
        case .chamber: String(localized: "chamber")
        case .other(let name): name.replacingOccurrences(of: "_", with: " ")
        case nil: id
        }
    }

    // MARK: Start

    private func start(_ clearance: Clearance) {
        starting = true
        failure = nil
        Task {
            defer { starting = false }
            if let result = await store.uploadAndPrint(data, filename: filename, clearance: clearance) {
                onStarted(result)
                dismiss()
            } else {
                failure = store.lastError ?? String(localized: "The print didn't start.")
            }
        }
    }
}

private struct CheckText: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if let detail {
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}
