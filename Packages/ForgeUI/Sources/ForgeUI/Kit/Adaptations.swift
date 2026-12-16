// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import TipKit

// One wrapper of ours around each SwiftUI API that's new or likely to change (forge D-63,
// `docs/ui-rules.md` rule 13). Screens call these, so when iOS renames or replaces one, the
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

    /// Puts the Search tab (`Tab(role: .search)`) in its own circle at the tab bar's trailing
    /// end; tapping it turns the circle into the search field, above the keyboard. Apply it to a
    /// searchable `TabView`. In iOS 27 the search tab otherwise sits in the capsule like any tab.
    @ViewBuilder func searchTabInOwnCircle() -> some View {
        #if os(iOS)
        tabViewSearchActivation(.searchTabSelection)
        #else
        self
        #endif
    }

    /// A bar that sticks to the top (or bottom) of a scrolling page, under the navigation bar,
    /// with the scroll edge effect behind it. `spacing` separates it from the page's content when
    /// the page is scrolled to its edge; a list's first section otherwise touches the bar.
    func stickyBar<Content: View>(_ edge: VerticalEdge = .top, spacing: CGFloat = Tokens.Spacing.s,
                                  @ViewBuilder _ content: () -> Content) -> some View {
        safeAreaBar(edge: edge, spacing: spacing, content: content)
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

    /// Opens a pushed page or a sheet by zooming out of its source; a cross-fade where zooms
    /// aren't available.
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

private struct AdaptivePanel<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    let title: Text
    let panel: () -> Panel
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        // Not `.inspector`: on a page pushed inside a tab's navigation stack, iOS 27.2's inspector
        // pops the stack in a compact window, and in a regular one keeps the page from pushing or
        // leaves it blank. When that's fixed, the regular branch goes back to `.inspector`.
        if sizeClass == .compact {
            content.sheet(isPresented: $isPresented) {
                NavigationStack {
                    panel()
                        .navigationTitle(title)
                        .navigationBarTitleDisplayModeInline()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button { isPresented = false } label: { Label { Text("Done", bundle: .module, comment: "Closes the adaptive panel") } icon: { Image(systemName: "checkmark") } }
                            }
                        }
                }
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            }
        } else {
            HStack(spacing: 0) {
                content
                if isPresented {
                    Divider().ignoresSafeArea()
                    VStack(spacing: 0) {
                        HStack {
                            title.font(.headline).accessibilityAddTraits(.isHeader)
                            Spacer()
                            Button { isPresented = false } label: {
                                Label { Text("Done", bundle: .module, comment: "Closes the adaptive panel") } icon: { Image(systemName: "checkmark") }
                            }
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
                    .transition(.move(edge: .trailing))
                }
            }
            .paced(.forge(), value: isPresented)
        }
    }
}

private extension View {
    @ViewBuilder func navigationBarTitleDisplayModeInline() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

public extension EnvironmentValues {
    /// The theme's tint as a color, for APIs that take a `Color` rather than a shape style
    /// (`Glass.tint(_:)`). SwiftUI doesn't expose `.tint` as a color, so the theme sets this
    /// beside `.tint(_:)`; it's the system accent until then.
    @Entry var tintColor: Color = .accentColor
}
