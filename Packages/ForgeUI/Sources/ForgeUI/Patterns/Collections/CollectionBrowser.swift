// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The collection browser: a grid or list of things you open, with the View menu (show as, sort,
// order, filters), select mode with its bottom actions (rule 12), and a context menu with a
// preview on each item (rule 19). Filters go above it in a `HorizontalMenu` under the bar, and
// search on the page with `.searchable`; the page shows `FilteredEmptyState` when they leave
// nothing.

/// How a collection lays out its items.
public enum CollectionLayout: String, CaseIterable, Identifiable, Sendable {
    case grid, list
    public var id: String { rawValue }

    public var name: LocalizedStringResource {
        switch self {
        case .grid: "Grid"
        case .list: "List"
        }
    }

    public var systemImage: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .list: "list.bullet"
        }
    }
}

/// One way to sort a collection, with the words for each direction ("Newest First").
public struct SortOption<Value: Hashable>: Identifiable {
    public let value: Value
    public let title: Text
    public let systemImage: String
    public let ascending: Text
    public let descending: Text
    public var id: Value { value }

    public init(_ value: Value, title: Text, systemImage: String, ascending: Text, descending: Text) {
        self.value = value
        self.title = title
        self.systemImage = systemImage
        self.ascending = ascending
        self.descending = descending
    }
}

/// The View menu in a collection's toolbar, nested as in Files and Photos: Show As (grid or
/// list), Sort By with the current sort as its subtitle, the order in the sort's own words,
/// and a Filter submenu. Its symbol fills while a filter is on (rule 42).
public struct CollectionViewMenu<Sort: Hashable, Filters: View>: View {
    @Binding private var layout: CollectionLayout
    @Binding private var sort: Sort
    @Binding private var ascending: Bool
    private let options: [SortOption<Sort>]
    private let isFiltering: Bool
    private let filters: Filters

    public init(layout: Binding<CollectionLayout>, sort: Binding<Sort>, ascending: Binding<Bool>, options: [SortOption<Sort>],
                isFiltering: Bool = false, @ViewBuilder filters: () -> Filters) {
        _layout = layout
        _sort = sort
        _ascending = ascending
        self.options = options
        self.isFiltering = isFiltering
        self.filters = filters()
    }

    public var body: some View {
        Menu {
            Picker(selection: $layout) {
                ForEach(CollectionLayout.allCases) { layout in
                    Label { Text(layout.name) } icon: { Image(systemName: layout.systemImage) }.tag(layout)
                }
            } label: {
                Text("Show As", bundle: .module, comment: "View menu: grid or list")
            }
            .pickerStyle(.palette)

            Picker(selection: $sort) {
                ForEach(options) { option in
                    Label { option.title } icon: { Image(systemName: option.systemImage) }.tag(option.value)
                }
            } label: {
                Label { Text("Sort By", bundle: .module, comment: "View menu: how the collection is sorted") } icon: {
                    Image(systemName: "arrow.up.arrow.down")
                }
            }
            .pickerStyle(.menu)

            if let current = options.first(where: { $0.value == sort }) {
                Picker(selection: $ascending) {
                    current.ascending.tag(true)
                    current.descending.tag(false)
                } label: {
                    Text("Order", bundle: .module, comment: "View menu: the sort's direction")
                }
                .pickerStyle(.inline)
            }

            if Filters.self != EmptyView.self {
                Menu {
                    filters
                } label: {
                    Label { Text("Filter", bundle: .module, comment: "View menu: filters") } icon: {
                        Image(systemName: "line.3.horizontal.decrease")
                    }
                }
            }
        } label: {
            Label { Text("View Options", bundle: .module, comment: "The View menu's button") } icon: {
                Image(systemName: isFiltering ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
        }
    }
}

public extension CollectionViewMenu where Filters == EmptyView {
    init(layout: Binding<CollectionLayout>, sort: Binding<Sort>, ascending: Binding<Bool>, options: [SortOption<Sort>]) {
        self.init(layout: layout, sort: sort, ascending: ascending, options: options) { EmptyView() }
    }
}

public extension View {
    /// Select mode for a collection page (rule 12): Select in the toolbar; while selecting, the
    /// title becomes the count ("3 Selected"), Select All and the check replace it, the tab bar
    /// steps aside, and `actions` sit in the bottom bar, waking once something is selected. It
    /// sets the page's title, so don't set one yourself, and binds the page's edit mode, so a
    /// `List(selection:)` in it shows its checks, and a two-finger swipe there starts selecting.
    func selectMode<Actions: View>(_ isSelecting: Binding<Bool>, selected: Int, total: Int, title: Text,
                                   selectAll: @escaping () -> Void, deselectAll: @escaping () -> Void,
                                   @ViewBuilder actions: @escaping () -> Actions) -> some View {
        modifier(SelectMode(isSelecting: isSelecting, selected: selected, total: total, title: title,
                            selectAll: selectAll, deselectAll: deselectAll, actions: actions))
    }
}

private struct SelectMode<Actions: View>: ViewModifier {
    @Binding var isSelecting: Bool
    let selected: Int
    let total: Int
    let title: Text
    let selectAll: () -> Void
    let deselectAll: () -> Void
    let actions: () -> Actions
    #if os(iOS)
    @State private var editMode: EditMode
    #endif

    init(isSelecting: Binding<Bool>, selected: Int, total: Int, title: Text,
         selectAll: @escaping () -> Void, deselectAll: @escaping () -> Void, actions: @escaping () -> Actions) {
        _isSelecting = isSelecting
        self.selected = selected
        self.total = total
        self.title = title
        self.selectAll = selectAll
        self.deselectAll = deselectAll
        self.actions = actions
        #if os(iOS)
        _editMode = State(initialValue: isSelecting.wrappedValue ? .active : .inactive)
        #endif
    }

    func body(content: Content) -> some View {
        content
            #if os(iOS)
            .environment(\.editMode, $editMode)
            .onChange(of: isSelecting) { _, selecting in editMode = selecting ? .active : .inactive }
            .onChange(of: editMode.isEditing) { _, editing in isSelecting = editing }
            #endif
            .navigationTitle(isSelecting ? countTitle : title)
            .toolbar {
                if isSelecting {
                    ToolbarItem(placement: Self.leading) {
                        Button {
                            selected == total ? deselectAll() : selectAll()
                        } label: {
                            selected == total && total > 0
                                ? Text("Deselect All", bundle: .module, comment: "Select mode: clears the selection")
                                : Text("Select All", bundle: .module, comment: "Select mode: selects every item")
                        }
                        .disabled(total == 0)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm) { isSelecting = false }
                    }
                    ToolbarItemGroup(placement: Self.bottom) {
                        actions().disabled(selected == 0)
                    }
                } else {
                    ToolbarItem(placement: Self.trailing) {
                        Button {
                            isSelecting = true
                        } label: {
                            Text("Select", bundle: .module, comment: "Enters select mode")
                        }
                        .disabled(total == 0)
                    }
                }
            }
            #if os(iOS)
            .toolbarVisibility(isSelecting ? .hidden : .automatic, for: .tabBar)
            #endif
            .sensoryFeedback(.selection, trigger: selected)
    }

    private var countTitle: Text {
        selected == 0
            ? Text("Select Items", bundle: .module, comment: "Select mode's title before anything is selected")
            : Text("\(selected) Selected", bundle: .module, comment: "Select mode's title: how many items are selected")
    }

    #if os(iOS)
    private static var leading: ToolbarItemPlacement { .topBarLeading }
    private static var trailing: ToolbarItemPlacement { .topBarTrailing }
    private static var bottom: ToolbarItemPlacement { .bottomBar }
    #else
    private static var leading: ToolbarItemPlacement { .navigation }
    private static var trailing: ToolbarItemPlacement { .primaryAction }
    private static var bottom: ToolbarItemPlacement { .automatic }
    #endif
}

/// A collection of things you open, as a grid of cards or a list of rows. Tapping an item pushes
/// its `route` value onto the enclosing `NavigationStack` (register it with
/// `navigationDestination(for:)`), or selects it in select mode; touching and holding shows its
/// context menu with a larger preview. Give it `zoom` and the item's page can zoom out of its
/// card (`zoomTransition(from: item.id, in: zoom)` on the destination). Pair it with
/// `selectMode`, which binds the edit mode the list's selection follows. While `isLoading`, each
/// item prints itself in (rule 47); lay it out with sample items.
public struct CollectionBrowser<Data: RandomAccessCollection, Route: Hashable, Card: View, Row: View, MenuItems: View,
                                Preview: View>: View
where Data.Element: Identifiable {
    public typealias ID = Data.Element.ID

    private let data: Data
    private let layout: CollectionLayout
    @Binding private var selection: Set<ID>
    private let isSelecting: Bool
    private let minimumWidth: CGFloat
    private let isLoading: Bool
    private let zoom: Namespace.ID?
    private let route: (Data.Element) -> Route
    private let card: (Data.Element) -> Card
    private let row: (Data.Element) -> Row
    private let menu: (Data.Element) -> MenuItems
    private let preview: (Data.Element) -> Preview
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - route: The value an item's tap pushes, such as the item itself.
    ///   - minimumWidth: The narrowest a grid column gets (`CardSize.minimumWidth`); doubled at
    ///     the largest text sizes, so cards get a column of their own.
    public init(_ data: Data, layout: CollectionLayout, selection: Binding<Set<ID>>, isSelecting: Bool,
                minimumWidth: CGFloat = CardSize.regular.minimumWidth, isLoading: Bool = false, zoom: Namespace.ID? = nil,
                route: @escaping (Data.Element) -> Route,
                @ViewBuilder card: @escaping (Data.Element) -> Card,
                @ViewBuilder row: @escaping (Data.Element) -> Row,
                @ViewBuilder menu: @escaping (Data.Element) -> MenuItems,
                @ViewBuilder preview: @escaping (Data.Element) -> Preview) {
        self.data = data
        self.layout = layout
        _selection = selection
        self.isSelecting = isSelecting
        self.minimumWidth = minimumWidth
        self.isLoading = isLoading
        self.zoom = zoom
        self.route = route
        self.card = card
        self.row = row
        self.menu = menu
        self.preview = preview
    }

    public var body: some View {
        switch layout {
        case .grid: grid
        case .list: list
        }
    }

    private var grid: some View {
        let width = minimumWidth * (typeSize.isAccessibilitySize ? 2 : 1)
        let spacing = Tokens.Spacing.m
        return ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: width), spacing: spacing, alignment: .top)], spacing: spacing) {
                ForEach(data) { element in
                    gridCell(element)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, Tokens.Spacing.s)
        }
    }

    private func gridCell(_ element: Data.Element) -> some View {
        Group {
            if isSelecting {
                Button {
                    toggle(element)
                } label: {
                    card(element)
                }
            } else {
                NavigationLink(value: route(element)) {
                    card(element)
                }
            }
        }
        .buttonStyle(.card)
        .cardState(isLoading ? .loading : .normal)
        .selectionMark(isSelecting: isSelecting, isSelected: selection.contains(element.id))
        .modifier(ZoomSource(id: element.id, namespace: zoom))
        .modifier(ItemMenu(isEnabled: !isSelecting && !isLoading, menu: { menu(element) }, preview: { preview(element) }))
        .disabled(isLoading)
    }

    private var list: some View {
        List(selection: $selection) {
            ForEach(data) { element in
                Group {
                    if isSelecting {
                        row(element)
                    } else {
                        NavigationLink(value: route(element)) {
                            row(element)
                        }
                    }
                }
                .printingPlaceholder(isLoading: isLoading)
                .modifier(ZoomSource(id: element.id, namespace: zoom))
                .modifier(ItemMenu(isEnabled: !isSelecting && !isLoading, menu: { menu(element) }, preview: { preview(element) }))
            }
        }
    }

    private func toggle(_ element: Data.Element) {
        if selection.contains(element.id) {
            selection.remove(element.id)
        } else {
            selection.insert(element.id)
        }
    }
}

private struct ZoomSource<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.zoomSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

private struct ItemMenu<MenuItems: View, Preview: View>: ViewModifier {
    let isEnabled: Bool
    let menu: () -> MenuItems
    let preview: () -> Preview

    // An empty menu turns the context menu off, so its content keeps one identity either way.
    func body(content: Content) -> some View {
        content.contextMenu {
            if isEnabled { menu() }
        } preview: {
            if isEnabled { preview() }
        }
    }
}
