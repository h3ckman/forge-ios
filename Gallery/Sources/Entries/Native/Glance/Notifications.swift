// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlanceEntries {
    static let notifications = GalleryEntry(
        id: "native.notifications", name: "Notifications",
        summary: "A print that finished, failed or needs a look, told outside the app.",
        group: .glance, layer: .native,
        variants: [
            Variant("banner", "Banner"),
            Variant("expanded", "Expanded with actions"),
            Variant("stack", "Grouped stack"),
            Variant("time-sensitive", "Time sensitive"),
        ],
        controls: [.textLength, .choice("event", "Event", NotificationEvent.allCases.map(\.rawValue)),
                   .toggle("attachment", "Camera snapshot", true)],
        rules: [21, 25, 36, 41, 42],
        builtFrom: ["UNMutableNotificationContent", "UNNotificationCategory", "UNNotificationAction",
                    "UNNotificationActionIcon", ".interruptionLevel = .timeSensitive", "threadIdentifier",
                    "UNNotificationAttachment", "UNUserNotificationCenterDelegate"],
        usedIn: ["Printer (print finished, failed, paused)", "Scan (model ready)", "Settings › Notifications"],
        whenToUse: """
            Something people asked to hear about while they're away: a print finished, stopped or paused, the \
            first layer is down, a scan is ready. Title says what happened, the subtitle names the printer, the \
            body gives the detail in words. One print's notifications share a thread so they stack together. \
            Failed and paused prints are time sensitive and break through Focus; a finished print isn't. Actions \
            save a trip: View Camera, Pause. Stop opens Thingforge to confirm first.
            """,
        whenNotToUse: """
            Progress (the Live Activity follows it), tips or news, or anything that starts a print or moves the \
            printer. Never critical alerts.
            """,
        motion: """
            A banner slides down from the top, waits, and slides up into Notification Center; pulling it down \
            expands it with its actions. A stack fans out when tapped. With Reduce Motion they fade.
            """,
        snippet: """
            let content = UNMutableNotificationContent()
            content.title = "Print stopped"
            content.subtitle = "Ender 3 Pro"
            content.body = "tower.3mf: the filament ran out at layer 112."
            content.categoryIdentifier = "print-problem"
            content.threadIdentifier = printID
            content.interruptionLevel = .timeSensitive
            """,
        stage: .inline(minHeight: 320), backdrop: .photo
    ) { context in
        NotificationsStage(context: context)
            .id("\(context.variant).\(context.choice("event"))")
    }
}

private enum NotificationEvent: String, CaseIterable {
    case finished = "Finished", failed = "Failed", firstLayer = "First layer", paused = "Paused"

    var title: String {
        switch self {
        case .finished: "Print finished"
        case .failed: "Print stopped"
        case .firstLayer: "First layer done"
        case .paused: "Print paused"
        }
    }

    var body: String {
        switch self {
        case .finished: "tower.3mf took 2 h 14 min. Take it off the bed once it's cool."
        case .failed: "tower.3mf: the filament ran out at layer 112."
        case .firstLayer: "tower.3mf: have a look before you walk away."
        case .paused: "tower.3mf is waiting: the runout sensor tripped."
        }
    }

    var longBody: String {
        switch self {
        case .finished: "tower.3mf took 2 h 14 min and 31 g of Carbon Black PETG. Take it off the bed once it's cool."
        case .failed: "tower.3mf stopped at layer 112 of 260 because the filament ran out. The nozzle is cooling down."
        case .firstLayer: "tower.3mf finished its first layer. Have a look at the camera before you walk away."
        case .paused: "tower.3mf is paused at layer 112 because the runout sensor tripped. Load filament and resume."
        }
    }

    var timeSensitive: Bool { self == .failed || self == .paused }
}

private struct NotificationsStage: View {
    let context: EntryContext
    @State private var last: String?

    private var event: NotificationEvent {
        let chosen = NotificationEvent(rawValue: context.choice("event")) ?? .finished
        if context.variant == "time-sensitive" && !chosen.timeSensitive { return .failed }
        return chosen
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            switch context.variant {
            case "expanded": expanded
            case "stack": NotificationStack(context: context, event: event)
            default:
                NotificationCard(context: context, event: event, attachment: context.flag("attachment"))
                    .accessibilityIdentifier(context.id("banner"))
            }
            if let last {
                Text(last)
                    .font(.footnote)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Tokens.Spacing.s)
                    .padding(.vertical, Tokens.Spacing.xs)
                    .background(.black.opacity(0.5), in: .capsule)
            }
        }
        .frame(maxWidth: 440)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    // MARK: Expanded, with its actions

    private var expanded: some View {
        VStack(spacing: Tokens.Spacing.s) {
            NotificationCard(context: context, event: event, attachment: context.flag("attachment"), expanded: true)
                .accessibilityIdentifier(context.id("expanded"))
            VStack(spacing: 0) {
                action("View Camera", systemImage: "video") { last = context.text("Opens Thingforge at the camera.") }
                Divider()
                if event == .paused {
                    action("Resume", systemImage: "play") { last = context.text("Resumed from the notification.") }
                } else if event != .finished {
                    action("Pause", systemImage: "pause") { last = context.text("Paused from the notification.") }
                }
                if event != .finished {
                    Divider()
                    action("Stop Print…", systemImage: "stop.circle", destructive: true) {
                        last = context.text("Opens Thingforge to confirm the stop.")
                    }
                }
            }
            .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
        }
    }

    private func action(_ title: String, systemImage: String, destructive: Bool = false,
                        _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack {
                Text(context.text(title))
                Spacer(minLength: Tokens.Spacing.s)
                Image(systemName: systemImage)
            }
            .foregroundStyle(destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
            .padding(.horizontal, Tokens.Spacing.l)
            .frame(minHeight: Tokens.Size.hitTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(context.id(title.lowercased().replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "…", with: "")))
    }
}

/// One notification: the app's tile, what happened, the printer, the detail, and when.
private struct NotificationCard: View {
    let context: EntryContext
    let event: NotificationEvent
    var attachment = false
    var expanded = false
    var time = "now"

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            if expanded && attachment {
                GlassHeroArt(systemImage: "building.columns.fill", backdrop: .darkPhoto)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                    .overlay(alignment: .bottomLeading) {
                        Label(context.text("Ender 3 Pro camera"), systemImage: "video.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(Tokens.Spacing.s)
                    }
            }
            HStack(alignment: .top, spacing: Tokens.Spacing.m) {
                GlanceAppTile()
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    if event.timeSensitive {
                        Label(context.text("Time Sensitive"), systemImage: "clock.badge.exclamationmark.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(Tokens.Color.Printer.error))
                    }
                    HStack(alignment: .firstTextBaseline) {
                        Text(context.text(event.title))
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: Tokens.Spacing.s)
                        Text(context.text(time))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(context.text("Ender 3 Pro"))
                        .font(.subheadline.weight(.semibold))
                    Text(context.text(event.body, long: event.longBody))
                        .font(.subheadline)
                        .lineLimit(expanded ? nil : 2)
                }
                if !expanded && attachment {
                    RoundedRectangle(cornerRadius: Tokens.Radius.m)
                        .fill(Color.orange.gradient)
                        .overlay {
                            Image(systemName: "building.columns.fill")
                                .foregroundStyle(.white)
                        }
                        .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(Tokens.Spacing.m)
        .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
    }
}

/// One print's notifications, stacked by thread: the newest in front, the rest as edges behind.
/// A tap fans them out.
private struct NotificationStack: View {
    let context: EntryContext
    let event: NotificationEvent
    @Environment(\.forgeMotion) private var motion
    @State private var open = false

    private var thread: [(NotificationEvent, String)] {
        let earlier: [(NotificationEvent, String)] = [(.firstLayer, "1 h ago"), (.paused, "2 h ago")]
        return [(event, "now")] + earlier.filter { $0.0 != event }.prefix(2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            if open {
                HStack {
                    Text(context.text("Thingforge"))
                        .font(.title3.weight(.semibold))
                    Spacer()
                    Button(context.text("Show Less"), systemImage: "chevron.up") { open = false }
                        .buttonStyle(.glass)
                        .accessibilityIdentifier(context.id("show-less"))
                }
                .foregroundStyle(.white)
                ForEach(Array(thread.enumerated()), id: \.offset) { _, item in
                    NotificationCard(context: context, event: item.0, time: item.1)
                }
            } else {
                Button { open = true } label: {
                    ZStack(alignment: .top) {
                        ForEach(Array(thread.enumerated().reversed()), id: \.offset) { index, item in
                            NotificationCard(context: context, event: item.0, time: item.1)
                                .opacity(index == 0 ? 1 : 0.7)
                                .scaleEffect(1 - Double(index) * 0.05, anchor: .bottom)
                                .offset(y: Double(index) * Tokens.Spacing.s)
                                .allowsHitTesting(index == 0)
                                .accessibilityHidden(index != 0)
                        }
                    }
                    .padding(.bottom, Double(thread.count - 1) * Tokens.Spacing.s)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text(context.text("\(thread.count - 1) more from this print")))
                .accessibilityIdentifier(context.id("stack"))
            }
        }
        .animation(motion.resolve(.forge()), value: open)
    }
}
