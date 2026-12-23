// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import PrinterKit

/// The print bar's words, kept apart from the view so tests can read them.
enum PrintAccessoryText {
    /// The file being printed, without its folder or extension.
    static func file(_ snapshot: PrinterSnapshot) -> String {
        guard let file = snapshot.job?.file, !file.isEmpty else { return String(localized: "Printing") }
        return ((file as NSString).lastPathComponent as NSString).deletingPathExtension
    }

    /// "42 % · 1 h 12 m left", or "Paused · 42 %".
    static func detail(progress: Double?, timeLeft: TimeInterval?, paused: Bool) -> String {
        var parts: [String] = []
        if paused { parts.append(String(localized: "Paused")) }
        if let progress { parts.append(progress.formatted(.percent.precision(.fractionLength(0)))) }
        if !paused, let timeLeft {
            let left = Duration.seconds(timeLeft).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
            parts.append(String(localized: "\(left) left"))
        }
        return parts.joined(separator: " · ")
    }

    static func spoken(_ snapshot: PrinterSnapshot, progress: Double?, timeLeft: TimeInterval?, paused: Bool) -> String {
        String(localized: "Current print: \(file(snapshot)), \(detail(progress: progress, timeLeft: timeLeft, paused: paused))")
    }
}

/// When the print bar shows: only while the selected printer has a job (printing or paused),
/// never on Printer itself (it would repeat the page), and never while a screen has asked for
/// the room with `.hidesPrintBar()`.
enum PrintBarVisibility {
    static func isShown(hasJob: Bool, tab: RootView.Section, hiddenByScreen: Bool) -> Bool {
        hasJob && !tab.isPrinter && !hiddenByScreen
    }
}

/// The screens showing now that asked to hide the print bar.
@MainActor @Observable
final class PrintBarRequests {
    private(set) var hiders: Set<UUID> = []
    var isHidden: Bool { !hiders.isEmpty }

    func hide(_ id: UUID) { hiders.insert(id) }
    func release(_ id: UUID) { hiders.remove(id) }
}

extension EnvironmentValues {
    /// Where `.hidesPrintBar()` asks; `RootView` provides it.
    @Entry var printBarRequests: PrintBarRequests?
}

extension View {
    /// Hides the current-print bar while this view shows, for a screen that needs the room
    /// (Create's camera page). Outside `RootView` it does nothing.
    func hidesPrintBar(_ hides: Bool = true) -> some View {
        modifier(HidesPrintBar(hides: hides))
    }
}

private struct HidesPrintBar: ViewModifier {
    let hides: Bool
    @Environment(\.printBarRequests) private var requests
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { update(hides) }
            .onDisappear { requests?.release(id) }
            .onChange(of: hides) { _, hides in update(hides) }
    }

    private func update(_ hides: Bool) {
        if hides { requests?.hide(id) } else { requests?.release(id) }
    }
}
