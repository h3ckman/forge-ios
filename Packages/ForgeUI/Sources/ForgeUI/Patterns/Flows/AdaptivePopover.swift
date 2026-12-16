// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What a popover becomes in a compact window (an iPhone, a narrow iPad window).
public enum CompactPopover: String, CaseIterable, Identifiable, Sendable {
    /// A sheet at a medium detent that can grow: the system's own adaptation, for content that
    /// needs room (a list, a form).
    case sheet
    /// It stays a popover, pointing at its button: for a few rows over a sheet, where a sheet
    /// would stack a second one (`docs/ui-rules.md` rule 15).
    case popover

    public var id: String { rawValue }
}

public extension View {
    /// A popover from this view on iPad and in regular windows, and in a compact window a sheet
    /// at a medium detent or still a popover, as `compact` asks (rule 21). Tapping outside
    /// closes it on iPad; on iPhone a swipe down closes the sheet, and the content's own Done
    /// closes either.
    func adaptivePopover<Content: View>(isPresented: Binding<Bool>, compact: CompactPopover = .sheet,
                                        arrowEdge: Edge? = nil,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
        popover(isPresented: isPresented, arrowEdge: arrowEdge) {
            content()
                .frame(minWidth: Tokens.Size.inspectorWidth, idealWidth: Tokens.Size.inspectorWidth)
                .presentationCompactAdaptation(compact == .sheet ? .sheet : .popover)
                .presentationDetents([.medium, .large])
        }
    }
}

/// A filter menu's label that says what it's doing: the filter symbol while nothing's filtered,
/// and once something is, a filled symbol beside what's on ("PETG · Under 1 h") in the tint, so
/// a shorter list is never a mystery. Mail's "Filtered by Unread" is the model.
public struct FilterMenuLabel: View {
    private let title: Text
    private let summary: Text?
    private let count: Int
    private let systemImage: String

    /// - Parameters:
    ///   - title: what the menu is, for VoiceOver and while nothing's filtered: "Filter".
    ///   - summary: what's on, in a few words, or nil while nothing is.
    ///   - count: how many filters are on, for VoiceOver.
    public init(title: Text, summary: Text?, count: Int, systemImage: String = "line.3.horizontal.decrease") {
        self.title = title
        self.summary = summary
        self.count = count
        self.systemImage = systemImage
    }

    public var body: some View {
        Group {
            if let summary {
                Label {
                    summary.textRole(.button).lineLimit(1)
                } icon: {
                    Image(systemName: "\(systemImage).circle.fill")
                }
                .labelStyle(.titleAndIcon)
                .foregroundStyle(.tint)
                .transition(.opacity)
            } else {
                Label { title } icon: { Image(systemName: systemImage) }
                    .transition(.opacity)
            }
        }
        .contentTransition(.symbolEffect(.replace))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(summary.map { Text("\(count) on: \($0)", bundle: .module, comment: "Filter menu: how many filters are on, and which") }
                            ?? Text("Off", bundle: .module, comment: "Filter menu: no filters are on"))
    }
}

/// A sort for a menu: the field as a picker, a submenu that shows its value or a section of
/// checkmarks, and the order as a second picker in the field's own words ("Newest First",
/// "A to Z"), as Photos and Files do (rule 20).
public struct SortPicker<Field: Hashable & Sendable>: View {
    public struct Option: Identifiable {
        public let id: Field
        public let title: Text
        public let systemImage: String?
        /// The order's words for this field: ascending, then descending.
        public let ascending: Text
        public let descending: Text

        public init(_ id: Field, title: Text, systemImage: String? = nil, ascending: Text, descending: Text) {
            self.id = id
            self.title = title
            self.systemImage = systemImage
            self.ascending = ascending
            self.descending = descending
        }
    }

    private let title: Text
    private let systemImage: String
    private let options: [Option]
    @Binding private var field: Field
    @Binding private var ascending: Bool
    private let isSubmenu: Bool

    /// - Parameter isSubmenu: the fields as a submenu that shows its value (`pickerStyle(.menu)`),
    ///   or inline as a section of checkmarks.
    public init(_ title: Text, systemImage: String = "arrow.up.arrow.down", options: [Option], field: Binding<Field>,
                ascending: Binding<Bool>, isSubmenu: Bool = true) {
        self.title = title
        self.systemImage = systemImage
        self.options = options
        _field = field
        _ascending = ascending
        self.isSubmenu = isSubmenu
    }

    private var current: Option? { options.first { $0.id == field } }

    public var body: some View {
        Section {
            fields
            if let current {
                Picker(selection: $ascending) {
                    current.ascending.tag(true)
                    current.descending.tag(false)
                } label: {
                    Label { title } icon: { Image(systemName: systemImage) }
                }
                .pickerStyle(.inline)
            }
        }
    }

    @ViewBuilder private var fields: some View {
        let picker = Picker(selection: $field) {
            ForEach(options) { option in
                if let symbol = option.systemImage {
                    Label { option.title } icon: { Image(systemName: symbol) }.tag(option.id)
                } else {
                    option.title.tag(option.id)
                }
            }
        } label: {
            Label { title } icon: { Image(systemName: systemImage) }
        }
        if isSubmenu {
            picker.pickerStyle(.menu)
        } else {
            picker.pickerStyle(.inline)
        }
    }
}
