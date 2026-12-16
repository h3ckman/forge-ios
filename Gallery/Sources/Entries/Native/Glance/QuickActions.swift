// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlanceEntries {
    static let quickActions = GalleryEntry(
        id: "native.quick-actions", name: "Home Screen quick actions",
        summary: "Shortcuts into the app from a touch and hold on its icon.",
        group: .glance, layer: .native,
        variants: [
            Variant("printing", "With a print running"),
            Variant("recent", "With a recent model"),
            Variant("static", "Before the first launch"),
        ],
        controls: [.textLength, .toggle("system", "Show the system's items", true)],
        rules: [36, 42, 43],
        builtFrom: ["UIApplicationShortcutItem", "UIApplicationShortcutIcon(systemImageName:)",
                    "UIApplication.shared.shortcutItems", "Info.plist UIApplicationShortcutItems",
                    "UIWindowSceneDelegate.windowScene(_:performActionFor:completionHandler:)",
                    "UIScene.ConnectionOptions.shortcutItem", "UIApplicationDelegateAdaptor"],
        usedIn: ["Home Screen", "App Library", "iPad Dock"],
        whenToUse: """
            Up to four ways straight into a place in Thingforge: Scan an Object, Search, Printer, and one \
            dynamic item for what's happening now (the running print) or what was last open (a model). The \
            fixed ones come from Info.plist and exist from install; the dynamic one is set as the app goes to \
            the background, through UIApplication's shortcutItems, and goes when its print or model is gone. \
            The scene delegate routes the chosen item to its tab. SwiftUI has no view for these: they're \
            UIKit's UIApplicationShortcutItem, drawn here as a picture.
            """,
        whenNotToUse: """
            Anything that acts on its own without showing the app first: never Start Print or Stop Print \
            (D-17). Don't pad the list to four.
            """,
        motion: """
            The icon lifts, the Home Screen blurs, and the menu grows out of the icon; choosing an item zooms \
            the app open at that place. With Reduce Motion the menu and the launch fade.
            """,
        snippet: """
            UIApplication.shared.shortcutItems = [
                UIApplicationShortcutItem(
                    type: "app.thingforge.resume-print",
                    localizedTitle: "Resume tower.3mf",
                    localizedSubtitle: "Ender 3 Pro · 42 %",
                    icon: UIApplicationShortcutIcon(systemImageName: "printer.fill"),
                    userInfo: ["print": printID as NSString])
            ]
            """,
        stage: .inline(minHeight: 460), backdrop: .photo
    ) { context in
        QuickActionsStage(context: context)
    }
}

private struct QuickActionsStage: View {
    struct Item: Identifiable {
        let id: String
        let title: String
        var subtitle: String?
        let systemImage: String
        var destructive = false
    }

    let context: EntryContext
    @State private var last: String?

    private var appItems: [Item] {
        var items: [Item] = []
        switch context.variant {
        case "printing":
            items.append(Item(id: "resume", title: "Resume tower.3mf", subtitle: "Ender 3 Pro · 42 %", systemImage: "printer.fill"))
        case "recent":
            items.append(Item(id: "open", title: "Open Benchy", subtitle: "Last edited", systemImage: "cube"))
        default:
            break
        }
        items += [
            Item(id: "scan", title: "Scan an Object", systemImage: "cube.transparent"),
            Item(id: "search", title: "Search", systemImage: "magnifyingglass"),
            Item(id: "printer", title: "Printer", systemImage: "printer"),
        ]
        return items
    }

    private var systemItems: [Item] {
        [
            Item(id: "edit", title: "Edit Home Screen", systemImage: "apps.iphone"),
            Item(id: "share", title: "Share App", systemImage: "square.and.arrow.up"),
            Item(id: "remove", title: "Remove App", systemImage: "minus.circle", destructive: true),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            VStack(spacing: Tokens.Spacing.xs) {
                GlanceAppTile(size: .large)
                    .shadow(color: .black.opacity(0.3), radius: Tokens.Spacing.m, y: Tokens.Spacing.xs)
                    .scaleEffect(1.08)
                Text(context.text("Thingforge"))
                    .font(.caption)
                    .foregroundStyle(.white)
            }
            .padding(.leading, Tokens.Spacing.l)
            .accessibilityElement(children: .combine)
            VStack(spacing: Tokens.Spacing.s) {
                group(appItems)
                if context.flag("system") {
                    group(systemItems)
                }
            }
            .frame(maxWidth: 320)
            Text(last ?? context.text("Touch an item to see where it opens."))
                .font(.footnote)
                .foregroundStyle(.white)
                .padding(.horizontal, Tokens.Spacing.s)
                .padding(.vertical, Tokens.Spacing.xs)
                .background(.black.opacity(0.5), in: .capsule)
        }
        .frame(maxWidth: 440, alignment: .leading)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func group(_ items: [Item]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Divider() }
                Button {
                    last = destination(item)
                } label: {
                    HStack(spacing: Tokens.Spacing.m) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(context.text(item.title))
                            if let subtitle = item.subtitle {
                                Text(context.text(subtitle))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: Tokens.Spacing.s)
                        Image(systemName: item.systemImage)
                            .frame(width: Tokens.Spacing.xl)
                    }
                    .foregroundStyle(item.destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.s)
                    .frame(minHeight: Tokens.Size.hitTarget)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(context.id(item.id))
            }
        }
        .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
    }

    private func destination(_ item: Item) -> String {
        switch item.id {
        case "resume": context.text("Opens the Printer tab on tower.3mf.")
        case "open": context.text("Opens Benchy on the plate.")
        case "scan": context.text("Opens Create with the scanner ready.")
        case "search": context.text("Opens Search with the field focused.")
        case "printer": context.text("Opens the Printer tab.")
        default: context.text("The system's own item: Thingforge doesn't handle it.")
        }
    }
}
