// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension NavigationEntries {
    static let tabBar = GalleryEntry(
        id: "native.tab-bar", name: "Tab bar", summary: "Thingforge's five places, one tap apart.",
        group: .navigation, layer: .native,
        variants: [Variant("search-circle", "Search in Its Own Circle"), Variant("five-tabs", "Five Equal Tabs"),
                   Variant("badges", "Badges"), Variant("accessory", "Bottom Accessory"),
                   // It opens on Library, and UIKit slides the tab bar's selection there from
                   // the first tab, so a snapshot catches the slide part-way.
                   Variant("minimized", "Accessory Inline, Minimized", snapshotted: false)],
        states: [.full, .empty],
        controls: [.textLength,
                   .choice("tab", "Open tab", ShellTab.allCases.map(\.title), initial: ShellTab.discover.title)],
        rules: [4, 5, 6, 11],
        builtFrom: ["TabView(selection:)", "Tab(_:systemImage:value:)", "Tab(value:role: .search)", ".searchTabInOwnCircle()", ".badge(_:)",
                    ".statusAccessory (tabViewBottomAccessory)", ".minimizesTabBarOnScroll (tabBarMinimizeBehavior)",
                    "AccessoryStatus"],
        usedIn: ["The app's shell", "The Gallery's shell"],
        whenToUse: "For the app's top-level places, each with its own navigation stack, so moving between them keeps where you were in each.",
        whenNotToUse: "For actions (a tab only navigates), for switching views inside one page (a segmented or tabs picker), or for more than five places.",
        motion: "The selection glides between tabs in the glass bar; when the page scrolls down the bar shrinks to the open tab and the accessory slides inline. With Reduce Motion they cross-fade.",
        snippet: """
        TabView(selection: $tab) {
            Tab("Library", systemImage: "books.vertical", value: .library) { LibraryPage() }
            Tab("Printer", systemImage: "printer", value: .printer) { PrinterPage() }
                .badge(lastPrintFailed ? Text("!") : nil)
            Tab(value: .search, role: .search) { SearchPage() }
        }
        .searchable(text: $query)
        .searchTabInOwnCircle()
        .minimizesTabBarOnScroll()
        .statusAccessory(isEnabled: isPrinting) { PrintStatusButton() }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        TabBarStage(context: context)
    }

    static let tabBarChoice = GalleryEntry(
        id: "native.tab-bar-choice", name: "Tab bar: the checkpoint choice",
        summary: "Search in its own circle, or a fifth equal tab: pick one at checkpoint 0a.",
        group: .navigation, layer: .native, status: .needsReview,
        variants: [Variant("side-by-side", "Side by Side")],
        states: [.full],
        controls: [.textLength,
                   .choice("tab", "Open tab", ShellTab.allCases.map(\.title), initial: ShellTab.library.title),
                   .toggle("accessory", "Print running", true)],
        rules: [1, 4, 6, 11],
        builtFrom: ["TabView", "Tab(value:role: .search)", "Tab(_:systemImage:value:)", ".statusAccessory"],
        usedIn: ["The app's shell"],
        whenToUse: "At checkpoint 0a, to decide rule 4's open question with both bars live: Search apart in its own circle at the trailing end (the system's search tab), or Search as a fifth tab like the others (D-33's option).",
        whenNotToUse: "Once the choice is made, this entry goes; the Tab bar entry keeps the one we chose.",
        motion: "Each bar moves as the Tab bar entry does; tapping a tab in either phone switches its page.",
        snippet: """
        // A: Search in its own circle
        Tab(value: .search, role: .search) { SearchPage() }
        // B: Search as a fifth equal tab
        Tab("Search", systemImage: "magnifyingglass", value: .search) { SearchPage() }
        """,
        stage: .screen, backdrop: .grouped
    ) { context in
        TabBarChoiceStage(context: context)
    }
}

private struct TabBarStage: View {
    let context: EntryContext

    var body: some View {
        NavigationEntries.ShellTabView(context: context, options: options, selection: selection)
            .id("\(context.variant).\(context.choice("tab")).\(context.state.rawValue)")
    }

    private var selection: NavigationEntries.ShellTab {
        context.variant == "minimized" ? .library : NavigationEntries.ShellTab(sample: context.choice("tab"))
    }

    private var options: NavigationEntries.ShellOptions {
        var options = NavigationEntries.ShellOptions()
        options.searchInCircle = context.variant != "five-tabs"
        options.printerBadge = context.variant == "badges"
        options.printAccessory = context.variant == "accessory" || context.variant == "minimized"
        options.minimizesOnScroll = context.variant == "minimized"
        options.libraryCount = context.variant == "minimized" ? 50 : Samples.models.count
        options.empty = context.state == .empty
        return options
    }
}

/// Both tab bars side by side, each in a phone-shaped frame drawn at a phone's size and scaled
/// to fit, with a caption under it. At the accessibility text sizes the two stack, and the page
/// scrolls from its top so nothing starts above the stage.
private struct TabBarChoiceStage: View {
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var typeSize

    private var optionsLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.xl))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Tokens.Spacing.l))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Tokens.Spacing.l) {
                VStack(spacing: Tokens.Spacing.xxs) {
                    Text("Checkpoint 0a · Pick one")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Text("Where Search sits in the tab bar")
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                }
                optionsLayout {
                    option(letter: "A", searchInCircle: true, title: Text("Search in its own circle"),
                           detail: Text("Four tabs, and Search apart at the trailing end: iOS's own search tab."))
                    option(letter: "B", searchInCircle: false, title: Text("Five equal tabs"),
                           detail: Text("Search as a fifth tab like the others: D-33's option."))
                }
            }
            // Padding, not `contentMargins`: margins reach every scroll view inside, and would
            // inset the lists in the phone frames too.
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func option(letter: String, searchInCircle: Bool, title: Text, detail: Text) -> some View {
        VStack(spacing: Tokens.Spacing.m) {
            PhoneFrame {
                NavigationEntries.ShellTabView(context: context, options: options(searchInCircle: searchInCircle),
                                               selection: NavigationEntries.ShellTab(sample: context.choice("tab")))
                    .id("\(context.choice("tab")).\(context.flag("accessory"))")
            }
            .accessibilityIdentifier(context.id("option-\(letter.lowercased())"))
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                Text(verbatim: letter)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(Tokens.Spacing.xs)
                    .frame(minWidth: Tokens.Size.hitTarget * 0.6, minHeight: Tokens.Size.hitTarget * 0.6)
                    .background(.tint, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    title.font(.subheadline.weight(.semibold))
                    detail.font(.caption).foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity)
    }

    private func options(searchInCircle: Bool) -> NavigationEntries.ShellOptions {
        var options = NavigationEntries.ShellOptions()
        options.searchInCircle = searchInCircle
        options.printAccessory = context.flag("accessory")
        return options
    }
}

/// A live screen drawn at a phone's size and scaled to the width it's given, keeping its
/// proportions and staying touchable.
private struct PhoneFrame<Content: View>: View {
    private let canvas = CGSize(width: 390, height: 780)
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Tokens.Radius.xl * 1.5, style: .continuous)
        Color.clear
            .aspectRatio(canvas.width / canvas.height, contentMode: .fit)
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    content
                        .frame(width: canvas.width, height: canvas.height)
                        .scaleEffect(proxy.size.width / canvas.width, anchor: .topLeading)
                }
            }
            .background(Backdrop.groupedBackground)
            .clipShape(shape)
            .overlay { shape.strokeBorder(.separator, lineWidth: 1) }
            .shadow(color: .black.opacity(0.12), radius: Tokens.Spacing.m, y: Tokens.Spacing.xs)
    }
}
