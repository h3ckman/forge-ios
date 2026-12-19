// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// Describe It: say what you need, and AI fills in the rest. Confirming puts the words in the
/// draft, opens the typing page and runs Suggest Values there; once generators exist, the same
/// confirm asks AI to pick one. Shown only while AI is on (UI-28 marks it).
struct DescribeItSheetView: View {
    @Bindable var session: CaptureSession
    /// Who answers: "Apple Intelligence", "Claude"; nil when no model is ready yet.
    let providerName: String?
    let onConfirm: (String) -> Void
    @State private var text: String
    @State private var picked = DescriptionStarter.allCases.map { _ in false }
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    init(session: CaptureSession, providerName: String?, onConfirm: @escaping (String) -> Void) {
        self.session = session
        self.providerName = providerName
        self.onConfirm = onConfirm
        _text = State(initialValue: session.description)
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(text: $text, prompt: Text("What do you need? A hook for a 20 mm rail…", tableName: "Create",
                                                         comment: "Describe It: the field's prompt"), axis: .vertical) {
                        Text("Description", tableName: "Create", comment: "Describe It: the field's name")
                    }
                    .lineLimit(3...8)
                    .focused($focused)
                    .accessibilityIdentifier("create.describe-it.text")
                    if trimmed.isEmpty {
                        FlowLayout {
                            ForEach(Array(DescriptionStarter.allCases.enumerated()), id: \.offset) { index, starter in
                                Toggle(isOn: $picked[index]) { Text(verbatim: starter.title) }
                                    .toggleStyle(.chip)
                            }
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text("Ways to start", tableName: "Create", comment: "Describe It: the starter chips"))
                    }
                } footer: {
                    footer
                }
                Section {
                    AIAssistanceMenu(assistance: $session.aiAssistance, tier: session.tier)
                }
            }
            .navigationTitle(Text("Describe It", tableName: "Create", comment: "Describe It: the sheet's title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier("create.describe-it.close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { onConfirm(trimmed) }
                        .disabled(trimmed.isEmpty)
                        .accessibilityLabel(Text("Make It", tableName: "Create", comment: "Describe It: confirms and fills the part"))
                        .accessibilityIdentifier("create.describe-it.make-it")
                }
            }
            .onChange(of: picked) { _, picked in
                guard let index = picked.firstIndex(of: true) else { return }
            let starter = DescriptionStarter.allCases[index]
                text = starter.text
                self.picked = DescriptionStarter.allCases.map { _ in false }
                focused = true
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var footer: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.xs) {
            AIMark()
            if let providerName {
                Text("Uses \(providerName)", tableName: "Create", comment: "Describe It: which AI answers")
            } else {
                Text("Uses the AI chosen in Settings › AI", tableName: "Create", comment: "Describe It: AI before a model is ready")
            }
        }
    }
}
