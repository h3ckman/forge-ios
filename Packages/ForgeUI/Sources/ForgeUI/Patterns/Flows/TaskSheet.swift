// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A sheet for one task, creating or editing one thing: Close (X) leading, the title centered,
/// and the check trailing, gray until the form is valid and changed, then filled with the tint
/// (`docs/ui-rules.md` rules 16 and 17). Closing with changes asks first, from the X or a swipe
/// down (rule 21). While saving, a spinner stands in the check's place and the form waits.
///
/// Put it inside `.sheet`, with the detents the form needs; its content is usually a `Form`,
/// and may push steps inside the sheet's own navigation (rule 15), each with a back circle.
public struct TaskSheet<Content: View>: View {
    /// The words for closing with changes.
    public typealias DiscardWords = TaskSheetDiscardWords

    private let title: Text
    private let isValid: Bool
    private let hasChanges: Bool
    private let isSaving: Bool
    private let discardWords: DiscardWords
    private let onConfirm: () -> Void
    private let onClose: (() -> Void)?
    private let content: Content
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDiscard = false

    /// - Parameters:
    ///   - isValid: whether the form can be saved as it is.
    ///   - hasChanges: whether anything differs from where it started; closing then asks first.
    ///   - isSaving: shows a spinner in the check's place and holds the form and the sheet.
    ///   - onConfirm: the check: save, then close the sheet (or set `isSaving` while it saves).
    ///   - onClose: closing without saving; nil dismisses the sheet.
    public init(title: Text, isValid: Bool = true, hasChanges: Bool, isSaving: Bool = false, discardWords: DiscardWords,
                onConfirm: @escaping () -> Void, onClose: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.isValid = isValid
        self.hasChanges = hasChanges
        self.isSaving = isSaving
        self.discardWords = discardWords
        self.onConfirm = onConfirm
        self.onClose = onClose
        self.content = content()
    }

    public var body: some View {
        NavigationStack {
            content
                .disabled(isSaving)
                .scrollDismissesKeyboard(.interactively)
                .navigationTitle(title)
                .inlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) {
                            if hasChanges { confirmsDiscard = true } else { close() }
                        }
                        .disabled(isSaving)
                        .keyboardShortcut(.cancelAction)
                        // Anchored to the X, which started it (rule 21).
                        .confirmationDialog(discardWords.question, isPresented: $confirmsDiscard, titleVisibility: .visible) {
                            Button(role: .destructive) { close() } label: { discardWords.discard }
                            Button(role: .cancel) {} label: { discardWords.keepEditing }
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if isSaving {
                            ProgressView()
                        } else {
                            Button(role: .confirm, action: onConfirm)
                                .disabled(!(isValid && hasChanges))
                        }
                    }
                }
        }
        .interactiveDismissDisabled(isSaving)
        .confirmsSwipeToDismiss(hasChanges && !isSaving, words: discardWords) { onClose?() }
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }
}

/// The words for closing with changes.
public struct TaskSheetDiscardWords {
    public let question: Text
    public let discard: Text
    public let keepEditing: Text

    /// - Parameters:
    ///   - question: the dialog's title: "Discard your changes?"
    ///   - discard: the destructive choice: "Discard Changes".
    ///   - keepEditing: the way back: "Keep Editing".
    public init(question: Text, discard: Text, keepEditing: Text) {
        self.question = question
        self.discard = discard
        self.keepEditing = keepEditing
    }
}

private extension View {
    @ViewBuilder func inlineNavigationTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// Swiping the sheet down with changes asks first; before iOS 27 it holds the sheet instead.
    @ViewBuilder func confirmsSwipeToDismiss(_ asks: Bool, words: TaskSheetDiscardWords,
                                             discarded: @escaping () -> Void) -> some View {
        if #available(iOS 27, macOS 15, *) {
            dismissalConfirmationDialog(words.question, shouldPresent: asks) {
                Button(role: .destructive, action: discarded) { words.discard }
            }
        } else {
            interactiveDismissDisabled(asks)
        }
    }
}

#Preview("Task sheet") {
    @Previewable @State var name = ""
    TaskSheet(title: Text(verbatim: "New Filament"), isValid: !name.isEmpty, hasChanges: !name.isEmpty,
              discardWords: .init(question: Text(verbatim: "Discard your changes?"), discard: Text(verbatim: "Discard Changes"),
                                  keepEditing: Text(verbatim: "Keep Editing")),
              onConfirm: {}) {
        Form { TextField(text: $name) { Text(verbatim: "Name") } }
    }
}
