// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// The typing page's bar: Make It leads (it builds the part, saves it in Library and opens it on
/// the plate), with what it still needs under it, then Save Draft, which keeps the draft in
/// Library without a model: as a new project, or in the one it was continued from.
struct TypingActionsView: View {
    let session: CaptureSession
    let isSaving: Bool
    let isMaking: Bool
    /// Builds the part or Scan's model; nil when there's nothing to build from.
    let onMakeIt: (() -> Void)?
    let onSave: () -> Void
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayUnits) private var units

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            if verticalSizeClass == .compact && !typeSize.isAccessibilitySize {
                HStack(spacing: Tokens.Spacing.m) {
                    makeIt
                    save
                }
            } else {
                makeIt
            }
            if let blocker, !session.isEmpty || !session.description.isEmpty {
                Text(verbatim: blocker)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("create.typing.blocker")
            }
            if verticalSizeClass != .compact || typeSize.isAccessibilitySize {
                save
            }
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.vertical, Tokens.Spacing.s)
    }

    private var makeIt: some View {
        Button {
            onMakeIt?()
        } label: {
            if isMaking {
                HStack(spacing: Tokens.Spacing.s) {
                    ProgressView()
                    Text("Making…", tableName: "Create", comment: "Typing page: Make It while it builds")
                }
            } else {
                Label { Text("Make It", tableName: "Create", comment: "Typing page: builds the part") } icon: { Image(systemName: "hammer") }
            }
        }
        .actionButton(.primary, fillsWidth: true)
        .disabled(!canMake || isMaking || isSaving)
        .accessibilityHint(Text("Builds it, saves it in Library and opens it on the plate", tableName: "Create", comment: "Typing page: Make It's hint"))
        .accessibilityIdentifier("create.typing.make-it")
    }

    private var save: some View {
        Button {
            onSave()
        } label: {
            if isSaving {
                ProgressView()
            } else {
                Text("Save Draft", tableName: "Create", comment: "Typing page: keeps the draft in Library")
            }
        }
        .buttonStyle(.borderless)
        .frame(minHeight: Tokens.Size.hitTarget)
        .disabled(session.isEmpty || isSaving || isMaking)
        .accessibilityHint(session.saved == nil
            ? Text("Keeps what you have in Library as a new project, without a model", tableName: "Create", comment: "Typing page: Save Draft's hint")
            : Text("Keeps what you have in its project in Library, without a model", tableName: "Create", comment: "Typing page: Save Draft's hint, for a draft continued from Library"))
        .accessibilityIdentifier("create.typing.save-draft")
    }

    private var canMake: Bool {
        guard onMakeIt != nil else { return false }
        return session.goal == .scan || session.partPlan.isReady
    }

    /// Why Make It can't go yet.
    private var blocker: String? {
        switch session.goal {
        case .scan: onMakeIt == nil ? String(localized: "Make It builds a model once there are 20 photos or a walk-around.") : nil
        case .part: session.partPlan.blocker(units: units)
        }
    }
}
