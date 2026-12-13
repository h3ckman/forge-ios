// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import PrinterKit

/// The current-print bar above the tab bar (`tabViewBottomAccessory`; mockups round 3, Flow 1):
/// the file, how far along, the time left and Pause. A tap opens Printer. When the tab bar
/// minimises on scroll it sits inline beside the selected tab with the file and Pause only.
struct PrintAccessory: View {
    let store: PrinterStore
    var openPrinter: () -> Void
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        HStack(spacing: 12) {
            Button(action: openPrinter) {
                HStack(spacing: 10) {
                    ProgressRing(progress: store.progress ?? 0)
                        .frame(width: 24, height: 24)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(PrintAccessoryText.file(store.snapshot))
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        if placement != .inline {
                            Text(PrintAccessoryText.detail(progress: store.progress, timeLeft: store.timeLeft, paused: store.isPaused))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(PrintAccessoryText.spoken(store.snapshot, progress: store.progress, timeLeft: store.timeLeft, paused: store.isPaused))
            .accessibilityHint(Text("Opens Printer"))
            if store.can(.jobControlling) {
                Group {
                    if store.isPaused {
                        Button("Resume", systemImage: "play.fill") { Task { await store.resume() } }
                    } else {
                        Button("Pause", systemImage: "pause.fill") { Task { await store.pause() } }
                    }
                }
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .buttonStyle(.plain)
                .frame(minWidth: 32, minHeight: 32)
                .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, 14)
        // The bar has a fixed height: larger text would clip, so it stops growing at the
        // largest non-accessibility size and a long press shows it full size instead.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityShowsLargeContentViewer {
            Label(PrintAccessoryText.spoken(store.snapshot, progress: store.progress, timeLeft: store.timeLeft, paused: store.isPaused),
                  systemImage: "printer")
        }
    }
}

/// How far the print is, as a ring.
private struct ProgressRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 3)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(.tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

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
