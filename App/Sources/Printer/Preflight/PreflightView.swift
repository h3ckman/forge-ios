// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// Before Printing: the checklist before a remote start (forge D-17), built from the
/// connection's capabilities (D-39). The checks follow the printer live: if it starts something
/// else while this is open, the start is blocked again. Start Print is the one filled button,
/// full width at the bottom, gray until every check is passed or ticked, as Health's
/// questionnaires hold Begin until the consent row is ticked; it's the only thing here that
/// starts a print.
struct PreflightView: View {
    let store: PrinterStore
    let record: PrinterRecord?
    let filename: String
    let data: Data
    let requirements: PrintRequirements
    /// Why the file itself can't be printed now, whatever the printer says; nil when it can.
    var blocker: String?
    /// Presented as a sheet, it owns its stack and closes with an X; pushed, Back leaves it.
    var isSheet = false
    var onStarted: (UploadResult) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var ticked: Set<PreflightCheck.ID> = []
    @State private var starting = false
    @State private var failure: String?
    /// The first remote start shows the notification primer here, in place, before iOS asks.
    @State private var showingPrimer = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if isSheet {
            NavigationStack { step }
        } else {
            step
        }
    }

    /// The checklist, or once the print has started the first time, the notification primer
    /// in its place: a step of this flow rather than a sheet over it (UI-15).
    @ViewBuilder private var step: some View {
        if showingPrimer {
            NotificationPrimerView { turnOn in
                if turnOn { PrintNotifier.shared.askAtFirstPrint() }
                dismiss()
            }
            .navigationBarBackButtonHidden()
            .toolbar(.hidden, for: .navigationBar)
            .interactiveDismissDisabled()
            .onAppear { NotificationPrimer.markShown() }
        } else {
            page
        }
    }

    private var preflight: Preflight {
        store.preflight(machine: record?.machine, hardware: record?.hardware, requirements: requirements)
    }

    /// Permission to start: the preflight's own, and none while the file itself is blocked.
    static func clearance(from preflight: Preflight, confirmed: Set<PreflightCheck.ID>, blocker: String?) -> Clearance? {
        blocker == nil ? preflight.clearance(confirmed: confirmed) : nil
    }

    private var camera: PrinterCamera? { store.preflightWebcam.flatMap(PrinterCamera.init) }

    private var page: some View {
        let preflight = preflight
        let clearance = Self.clearance(from: preflight, confirmed: ticked, blocker: blocker)
        return Form {
            if let blocker {
                Section {
                    Label { Text(blocker) } icon: { Image(systemName: "exclamationmark.triangle") }
                        .foregroundStyle(Tokens.Color.Status.warning)
                }
                .accessibilityIdentifier("preflight.blocked")
            }
            Section {
                LabeledContent {
                    Text(filename)
                } label: {
                    Label("File", systemImage: "doc")
                }
                printer
            } footer: {
                Text("Check this is the printer in front of you. Only Start Print starts it.")
            }

            Section {
                ForEach(preflight.checks) { check in
                    PreflightCheckRowView(row: row(check), isTicked: $ticked[contains: check.id])
                    if check.showsWebcam, let camera {
                        PreflightCameraView(camera: camera)
                    }
                }
            } header: {
                Text("Checks")
            } footer: {
                if blocker != nil {
                    EmptyView()
                } else if preflight.isBlocked {
                    Text("Fix what failed to start this print.")
                } else if clearance == nil {
                    Text("Tick each check once you've looked.")
                }
            }
        }
        .navigationTitle("Before Printing")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isSheet {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .stickyBar(.bottom) { startBar(clearance) }
        .interactiveDismissDisabled(starting)
    }

    /// The printer's badge and name, and its address under the name.
    private var printer: some View {
        let address = PrinterConnectors.displayAddress(store.address)
        return LabeledContent {
            // At the accessibility sizes the row stacks, and the value starts at the leading edge.
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: Tokens.Spacing.xxs) {
                Text(record?.name ?? address)
                if record != nil, !address.isEmpty {
                    Text(address).font(.subheadline)
                }
            }
        } label: {
            Label {
                Text("Printer")
            } icon: {
                if let record {
                    IdentityBadge(record.touch, size: .small)
                } else {
                    Image(systemName: "printer")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func row(_ check: PreflightCheck) -> PreflightRow {
        PreflightRow(check, heaterName: heaterName, hasCamera: camera != nil,
                     fileMaterial: requirements.material, loadedMaterial: record?.hardware.loadedMaterial)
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

    /// Start Print, full width; while starting, a spinner in its place. A failure says what
    /// happened above it, and Start Print tries again.
    private func startBar(_ clearance: Clearance?) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            if let failure {
                Label {
                    Text(failure)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Tokens.Color.Status.warning)
                }
                .font(.callout)
                .accessibilityIdentifier("preflight.failure")
            }
            Button("Start Print", systemImage: "play.fill") {
                if let clearance { start(clearance) }
            }
            .actionButton(.primary, fillsWidth: true)
            .disabled(clearance == nil || starting)
            .opacity(starting ? 0 : 1)
            .accessibilityHidden(starting)
            .overlay {
                if starting {
                    ProgressView { Text("Starting the Print…") }
                        .labelsHidden()
                }
            }
            .accessibilityIdentifier("preflight.start")
        }
        .padding()
    }

    private func start(_ clearance: Clearance) {
        starting = true
        failure = nil
        Task {
            defer { starting = false }
            if let result = await store.uploadAndPrint(data, filename: filename, clearance: clearance) {
                onStarted(result)
                // The store leaves iOS's question to the primer.
                if await NotificationPrimer.isDue() {
                    showingPrimer = true
                } else {
                    dismiss()
                }
            } else {
                failure = store.lastError ?? String(localized: "The print didn't start.")
            }
        }
    }
}
