// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// Test Connection: connects to the address in the form and says what answered, or why nothing
/// did. What the printer reports fills the machine's empty fields, as connecting from the
/// Printer tab does.
struct PrinterTestSectionView: View {
    @Binding var draft: PrinterDraft
    /// The record's id, so a saved Moonraker printer is tested with its own key.
    let id: UUID
    @State var test = PrinterConnectionTest.untested
    @State private var running: Task<Void, Never>?

    var body: some View {
        Section {
            Button(action: run) {
                LabeledContent {
                    switch test {
                    case .untested: EmptyView()
                    case .testing: ProgressView()
                    case .reached:
                        result("Reached", systemImage: "checkmark.circle.fill", color: Tokens.Color.Status.success)
                    case .failed:
                        result("Not Reached", systemImage: "exclamationmark.triangle.fill", color: Tokens.Color.Status.warning)
                    }
                } label: {
                    Text(test == .testing ? "Testing…" : "Test Connection")
                }
            }
            .disabled(!draft.isValid || test == .testing)
            .accessibilityIdentifier("printer-setup.test")
        } footer: {
            switch test {
            case .reached(let identity):
                if let reported = Self.reported(identity) { Text(reported) }
            case .failed(let why):
                Text(why)
            default:
                EmptyView()
            }
        }
        .onChange(of: draft.address) { reset() }
        .onChange(of: draft.connector) { reset() }
        .onChange(of: draft.apiKey) { reset() }
        .onDisappear { running?.cancel() }
        .sensoryFeedback(.success, trigger: test) { _, now in
            if case .reached = now { true } else { false }
        }
    }

    /// A symbol and words side by side. A `Label` here is laid out as a row's own label, with the
    /// words under the symbol, which made the row three times as tall.
    private func result(_ title: LocalizedStringKey, systemImage: String, color: some ShapeStyle) -> some View {
        HStack(spacing: Tokens.Spacing.xs) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(title)
        }
        .foregroundStyle(color)
    }

    /// What the printer said it is: "Ender-3 Pro · Klipper v0.12.0 · Moonraker v0.9.3".
    static func reported(_ identity: PrinterIdentity) -> String? {
        let parts = [identity.printerModel, identity.firmware, identity.host].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func run() {
        test = .testing
        let tested = draft
        running = Task {
            let result = await PrinterConnectionTest.run(tested, id: id)
            guard !Task.isCancelled else { return }
            test = result
            if case .reached(let identity) = result { draft.propose(from: identity) }
        }
    }

    private func reset() {
        running?.cancel()
        test = .untested
    }
}
