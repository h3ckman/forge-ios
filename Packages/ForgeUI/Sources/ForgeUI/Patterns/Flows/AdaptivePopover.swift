// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

public extension View {
    /// A popover from this view on iPad and in regular windows, and in a compact window a sheet
    /// at a medium detent that can grow, the system's own adaptation (rule 21). Tapping outside
    /// closes it on iPad; on iPhone a swipe down closes the sheet, and the content's own Done
    /// closes either. Over a sheet, push inside it (rule 15) or use a `Menu` instead.
    func adaptivePopover<Content: View>(isPresented: Binding<Bool>, arrowEdge: Edge? = nil,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
        popover(isPresented: isPresented, arrowEdge: arrowEdge) {
            content()
                .frame(minWidth: Tokens.Size.inspectorWidth, idealWidth: Tokens.Size.inspectorWidth)
                .presentationCompactAdaptation(.sheet)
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
///
/// Its options are a `Picker`'s content: each field a `Label` (or `Text`) with a `.tag`, and
/// `.sortOrderTitles(ascending:descending:)` for the order's words.
public struct SortPicker<Field: Hashable & Sendable, Options: View>: View {
    private let title: Text
    private let systemImage: String
    private let options: Options
    @Binding private var field: Field
    @Binding private var ascending: Bool
    private let isSubmenu: Bool

    /// - Parameter isSubmenu: the fields as a submenu that shows its value (`pickerStyle(.menu)`),
    ///   or inline as a section of checkmarks.
    public init(_ title: Text, systemImage: String = "arrow.up.arrow.down", field: Binding<Field>,
                ascending: Binding<Bool>, isSubmenu: Bool = true, @ViewBuilder options: () -> Options) {
        self.title = title
        self.systemImage = systemImage
        self.options = options()
        _field = field
        _ascending = ascending
        self.isSubmenu = isSubmenu
    }

    public var body: some View {
        Section {
            fields
            SortOrderPicker(options: options, field: field, ascending: $ascending) {
                Label { title } icon: { Image(systemName: systemImage) }
            }
        }
    }

    @ViewBuilder private var fields: some View {
        let picker = Picker(selection: $field) {
            options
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

/// A sort's order in its current field's own words, as an inline picker; nothing while that
/// field has no `sortOrderTitles`. `SortPicker` and `CollectionViewMenu` share it.
struct SortOrderPicker<Field: Hashable, Options: View, PickerLabel: View>: View {
    let options: Options
    let field: Field
    @Binding var ascending: Bool
    @ViewBuilder let label: PickerLabel

    var body: some View {
        Group(subviews: options) { fields in
            if let titles = fields.first(where: { $0.containerValues.tag(for: Field.self) == field })?.containerValues.sortOrderTitles {
                Picker(selection: $ascending) {
                    titles.ascending.tag(true)
                    titles.descending.tag(false)
                } label: {
                    label
                }
                .pickerStyle(.inline)
            }
        }
    }
}

struct SortOrderTitles {
    let ascending: Text
    let descending: Text
}

extension ContainerValues {
    @Entry var sortOrderTitles: SortOrderTitles? = nil
}

public extension View {
    /// A sort field's words for its two orders, ascending then descending ("Oldest First",
    /// "Newest First"), read by `SortPicker` and `CollectionViewMenu`.
    func sortOrderTitles(ascending: Text, descending: Text) -> some View {
        containerValue(\.sortOrderTitles, SortOrderTitles(ascending: ascending, descending: descending))
    }
}
