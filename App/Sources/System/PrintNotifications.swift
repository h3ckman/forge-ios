// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import LiveActivityShared
import PrinterKit
import UserNotifications

/// The kinds of print notification, each switchable in Settings › Notifications.
enum PrintNotificationKind: String, CaseIterable, Identifiable, Sendable {
    case finished, failed, cancelled, paused, firstLayer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .finished: String(localized: "Print finished")
        case .failed: String(localized: "Print stopped by an error")
        case .cancelled: String(localized: "Print cancelled")
        case .paused: String(localized: "Print paused")
        case .firstLayer: String(localized: "First layer done")
        }
    }

    /// Needs a look now: shown through Focus and the Notification Summary.
    var isTimeSensitive: Bool { self == .failed || self == .paused || self == .firstLayer }

    /// The defaults key for the setting; every kind is on until switched off.
    var settingKey: String { "notifications.print.\(rawValue)" }

    func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: settingKey) as? Bool ?? true
    }
}

/// One notification's words, worked out from an event without touching UserNotifications,
/// so it can be tested.
struct PrintNotice: Equatable, Sendable {
    var kind: PrintNotificationKind
    var title: String
    var body: String

    /// `finding` is the printer doctor's account of how the job ended (forge D-50), when the
    /// checks have run; the printer's own message otherwise.
    init?(_ event: PrintEvent, printer: String, finding: String? = nil) {
        let file = event.file.map { ($0 as NSString).lastPathComponent } ?? String(localized: "The print")
        switch event {
        case .finished(_, let time):
            kind = .finished
            body = time.map { String(localized: "\(file) finished on \(printer) after \(Self.duration($0)).") }
                ?? String(localized: "\(file) finished on \(printer).")
        case .failed(_, let message):
            kind = .failed
            body = finding ?? message.map { String(localized: "\(file) stopped on \(printer): \($0)") }
                ?? String(localized: "\(file) stopped on \(printer). Open Thingforge to see what the printer reported.")
        case .cancelled(_, let message):
            kind = .cancelled
            body = finding ?? message.map { String(localized: "\(file) was cancelled on \(printer): \($0)") }
                ?? String(localized: "\(file) was cancelled on \(printer).")
        case .paused(_, let message):
            kind = .paused
            body = message.map { String(localized: "\(file) paused on \(printer): \($0)") }
                ?? String(localized: "\(file) paused on \(printer). It waits for you to resume it.")
        case .firstLayerDone:
            kind = .firstLayer
            body = String(localized: "Check the first layer of \(file) on \(printer): even lines, stuck down, no gaps.")
        case .started, .resumed:
            return nil
        }
        title = kind.title
    }

    private static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}

/// Posts the print notifications, locally, while the app runs or is briefly in the
/// background. Remote delivery (the app closed) needs the hub's APNs sender (forge D-13),
/// opt-in (D-24). Permission is asked when the first print starts, never at launch.
@MainActor
final class PrintNotifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = PrintNotifier()

    private let defaults: UserDefaults
    private static let askedKey = "notifications.asked"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
    }

    /// Show notifications even while Forge is open, so a pause on another tab isn't missed.
    func install() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// Asks once, in context: called when a print is started from Forge.
    func askAtFirstPrint() {
        guard !defaults.bool(forKey: Self.askedKey) else { return }
        defaults.set(true, forKey: Self.askedKey)
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        }
    }

    func post(_ notice: PrintNotice, printerID: UUID?) {
        guard notice.kind.isEnabled(in: defaults) else { return }
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        content.sound = .default
        content.interruptionLevel = notice.kind.isTimeSensitive ? .timeSensitive : .active
        content.threadIdentifier = "print.\(printerID?.uuidString ?? "export")"
        content.userInfo = ["url": PrintActivityLinks.printer.absoluteString]
        let request = UNNotificationRequest(identifier: "print.\(notice.kind.rawValue).\(UUID().uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let link = response.notification.request.content.userInfo["url"] as? String, let url = URL(string: link) else { return }
        await MainActor.run { _ = AppRouter.shared.open(url) }
    }
}
