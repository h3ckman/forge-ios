// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

// One wrapper of ours around each SwiftUI API that's new or likely to change (forge D-63,
// `docs/conventions/ui.md` rule 13). Screens call these, so when iOS renames or replaces one, the
// change is here, with any `#available` branch inside.

public extension View {
    /// Shrinks the tab bar to its current tab as the page scrolls down (iPhone).
    @ViewBuilder func minimizesTabBarOnScroll() -> some View {
        #if os(iOS)
        tabBarMinimizeBehavior(.onScrollDown)
        #else
        self
        #endif
    }

    /// Live status in the tab bar's bottom accessory: above the bar, or inline beside it once
    /// the bar minimizes. Hidden but kept in place while `isEnabled` is false, so pages don't jump.
    @ViewBuilder func statusAccessory<Content: View>(isEnabled: Bool = true,
                                                      @ViewBuilder _ content: () -> Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: isEnabled, content: content)
        } else {
            tabViewBottomAccessory { if isEnabled { content() } }
        }
        #else
        self
        #endif
    }

    /// Puts the Search tab (`Tab(role: .search)`) in its own circle at the trailing end of the
    /// tab bar that floats at the bottom (compact width); tapping it turns the circle into the
    /// search field, above the keyboard. In a regular-width window the sidebar-adaptable tab bar
    /// places the search tab itself, so search shows once. Apply it to a searchable `TabView`.
    /// In iOS 27 the search tab otherwise sits in the capsule like any tab.
    func searchTabInOwnCircle() -> some View {
        modifier(SearchTabActivation())
    }

    /// A bar that sticks to the top (or bottom) of a scrolling page, under the navigation bar,
    /// with the page blurred behind it as it scrolls under. `spacing` separates it from the page's
    /// content when the page is scrolled to its edge; a list's first section otherwise touches the
    /// bar. Nil leaves the system's spacing.
    ///
    /// At the top it isn't `safeAreaBar`: under a large title that one counts the title's folding
    /// twice (iOS 27.2), so the page runs ahead of the finger and the title flickers
    /// (h3ckman/forge-ios#412, `PinnedBarUITests`).
    @ViewBuilder func stickyBar<Content: View>(_ edge: VerticalEdge = .top, spacing: CGFloat? = Tokens.Spacing.s,
                                               @ViewBuilder _ content: () -> Content) -> some View {
        switch edge {
        case .top: modifier(PinnedTopBar(spacing: spacing, bar: content()))
        case .bottom: safeAreaBar(edge: .bottom, spacing: spacing, content: content)
        }
    }

    /// One of several scroll views side by side under one `stickyBar`, such as Library's columns.
    /// The bar follows a page's first scroll view only, so each column says when it's under the bar.
    /// With columns the bar stays put when one is pulled past its top, as the title does.
    func stickyBarColumn() -> some View {
        modifier(StickyBarColumn())
    }

    /// A panel of controls titled `title`: a column on the trailing side in a regular-width
    /// window, and a sheet at a medium detent in a compact one, which leaves the page behind it
    /// touchable. Both have Done.
    func adaptivePanel<Content: View>(isPresented: Binding<Bool>, title: Text,
                                      @ViewBuilder _ content: @escaping () -> Content) -> some View {
        modifier(AdaptivePanel(isPresented: isPresented, title: title, panel: content))
    }

    /// Marks a view as the source a zoom transition grows from.
    func zoomSource(id: some Hashable, in namespace: Namespace.ID) -> some View {
        matchedTransitionSource(id: id, in: namespace)
    }

    /// Opens a pushed page or a sheet by zooming out of its source; the platform's own
    /// transition where zooms aren't available (macOS).
    @ViewBuilder func zoomTransition(from id: some Hashable, in namespace: Namespace.ID) -> some View {
        #if os(iOS)
        navigationTransition(.zoom(sourceID: id, in: namespace))
        #else
        self
        #endif
    }

    /// A popover tip that points up at the toolbar's trailing buttons. Apply it to the top of a
    /// page's content, under the navigation bar: in iOS 27 a `popoverTip` on a toolbar item is
    /// never presented, so the tip anchors to the content just below the bar instead.
    func toolbarTip(_ tip: some Tip) -> some View {
        overlay(alignment: .topTrailing) {
            Color.clear
                .frame(width: Tokens.Size.hitTarget, height: 1)
                .padding(.trailing)
                .popoverTip(tip, arrowEdge: .top)
                .accessibilityHidden(true)
        }
    }

    /// A picker drawn as tabs (iOS 27), or segmented before it.
    @ViewBuilder func tabsPickerStyle() -> some View {
        if #available(iOS 27, macOS 27, *) {
            pickerStyle(.tabs)
        } else {
            pickerStyle(.segmented)
        }
    }
}

#if os(iOS)
public extension ToolbarContent {
    /// Marks a toolbar item as the source a zoom transition grows from: Add opening its sheet
    /// out of the + in the bar. The toolbar's counterpart of `View.zoomSource(id:in:)`; pair it
    /// with `zoomTransition(from:in:)` on the sheet's content. iOS only: macOS has no zoom.
    func zoomSource(id: some Hashable, in namespace: Namespace.ID) -> some ToolbarContent {
        matchedTransitionSource(id: id, in: namespace)
    }
}
#endif

/// The search tab's activation by size class: a value, not a branch, so the tab view keeps its
/// identity and state as an iPad window is resized across compact and regular.
private struct SearchTabActivation: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        #if os(iOS)
        content.tabViewSearchActivation(sizeClass == .compact ? .searchTabSelection : .automatic)
        #else
        content
        #endif
    }
}

/// One structure in every window, so resizing an iPad window keeps the page's state: the column
/// sits in the trailing safe area when the width is regular, and the sheet shows only when it's
/// compact.
private struct AdaptivePanel<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    let title: Text
    let panel: () -> Panel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.forgeMotion) private var motion

    // Not `.inspector`: on a page pushed inside a tab's navigation stack, iOS 27.2's inspector
    // pops the stack in a compact window, and in a regular one keeps the page from pushing or
    // leaves it blank. When that's fixed, this goes back to `.inspector`.
    func body(content: Content) -> some View {
        let isCompact = sizeClass == .compact
        content
            .safeAreaInset(edge: .trailing, spacing: 0) {
                if isPresented && !isCompact {
                    column.transition(motion.transition(.move(edge: .trailing)))
                }
            }
            .paced(.forge(), value: isPresented, moves: true)
            .sheet(isPresented: Binding(get: { isPresented && isCompact },
                                        set: { if !$0 && isCompact { isPresented = false } })) {
                NavigationStack {
                    panel()
                        .navigationTitle(title)
                        .inlineNavigationTitle()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(role: .close) { isPresented = false }
                            }
                        }
                }
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            }
    }

    private var column: some View {
        HStack(spacing: 0) {
            Divider().ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    title.font(.headline).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button(role: .close) { isPresented = false }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                }
                .padding(.horizontal)
                .padding(.vertical, Tokens.Spacing.s)
                panel()
            }
            .frame(width: Tokens.Size.inspectorWidth)
            .background(Backdrop.groupedBackground)
        }
    }
}

extension View {
    /// The navigation bar's inline title on iOS.
    @ViewBuilder func inlineNavigationTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    /// Swiping a sheet down while `asks` confirms with `words` first; before iOS 27 it holds the
    /// sheet instead.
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

/// `stickyBar` at the top: an inset, with iOS's bar material behind it while the page is under
/// it. It goes down with a page pulled past its top, as the large title does.
private struct PinnedTopBar<Bar: View>: ViewModifier {
    let spacing: CGFloat?
    let bar: Bar
    @State private var coversPage = false
    @State private var pull: CGFloat = 0
    /// Whether any column is under the bar; nil for a page that is one scroll view.
    @State private var coversColumns: Bool?
    /// False while the bar holds nothing, as Library's does in select mode.
    @State private var isPinned = false

    func body(content: Content) -> some View {
        let gap = spacing ?? 0
        let covers = coversColumns ?? coversPage
        content
            .environment(\.stickyBarGap, gap)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > gap } action: { _, covers in
                coversPage = covers
            }
            .onScrollGeometryChange(for: CGFloat.self) { max(0, -($0.contentOffset.y + $0.contentInsets.top)) } action: { _, pulled in
                pull = pulled
            }
            .onPreferenceChange(StickyBarColumnsKey.self) { coversColumns = $0 }
            .safeAreaInset(edge: .top, spacing: spacing) {
                Group(subviews: bar) { subviews in
                    if !subviews.isEmpty {
                        bar
                            .background {
                                Rectangle().fill(.bar)
                                    .ignoresSafeArea(edges: [.top, .horizontal])
                                    .opacity(covers ? 1 : 0)
                                    .paced(value: covers)
                            }
                            .offset(y: coversColumns == nil ? pull : 0)
                            .onAppear { isPinned = true }
                            .onDisappear { isPinned = false }
                    }
                }
            }
            // The material does its work, and with no title bar above, iOS's effect blurs the bar.
            // With nothing pinned there's no material, so the page fades under the title as usual.
            .scrollEdgeEffectHidden(isPinned, for: .top)
    }
}

private struct StickyBarColumn: ViewModifier {
    @Environment(\.stickyBarGap) private var gap
    @State private var isCovered = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { [gap] in $0.contentOffset.y + $0.contentInsets.top > gap } action: { _, covered in
                isCovered = covered
            }
            .preference(key: StickyBarColumnsKey.self, value: isCovered)
    }
}

/// Whether any column of a page is under its `stickyBar`; nil without columns.
private struct StickyBarColumnsKey: PreferenceKey {
    static var defaultValue: Bool? { nil }

    static func reduce(value: inout Bool?, nextValue: () -> Bool?) {
        guard let next = nextValue() else { return }
        value = next || value == true
    }
}

private extension EnvironmentValues {
    /// The space a `stickyBar` leaves above the page's content: scrolling through it covers nothing.
    @Entry var stickyBarGap: CGFloat = 0
}

public extension EnvironmentValues {
    /// The accent in use as a `Color`, for APIs that take a `Color` rather than a shape style
    /// (`Glass.tint(_:)`); SwiftUI doesn't expose `.tint` as one. `.appAppearance(_:)` sets it
    /// with the person's accent; it defaults to the asset catalog's `AccentColor`. It's always a
    /// concrete color, so it's safe to pass to `.tint(_:)`: `Color.accentColor` is the tint in
    /// use, and setting the tint to it would make the tint refer to itself.
    @Entry var tintColor: Color = .assetAccent
}

public extension Color {
    /// The app's `AccentColor` from its asset catalog, as a concrete color. Unlike
    /// `Color.accentColor`, which follows the tint in use, it doesn't change inside a tinted view.
    static let assetAccent = Color("AccentColor", bundle: .main)
}
