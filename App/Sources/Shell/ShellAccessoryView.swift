// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The tab bar's bottom accessory with the rebuilt screens (UI-6): the print's status while one
/// shows, and in demo mode a Demo capsule before it and Exit after it, so demo mode always says
/// it's on and how to leave (forge `docs/plans/done/ui-overhaul/11-demo.md`). Beside the capsule the
/// print says only the printer and how far along; inline beside the minimized bar, demo mode
/// keeps only the capsule and Exit. Exit asks first: it puts the person's own printers and
/// projects back.
struct ShellAccessoryView: View {
    let store: PrinterStore
    let record: PrinterRecord?
    /// The print's status shows (`PrintBarVisibility`).
    let showsPrint: Bool
    /// Demo mode, when its label shows; nil otherwise.
    let demo: DemoMode?
    var openPrinter: () -> Void
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @State private var confirmsExit = false

    var body: some View {
        HStack(spacing: 0) {
            if demo != nil {
                demoLabel
                    .padding(.leading, Tokens.Spacing.l)
            }
            if showsPrint, demo == nil {
                PrintStatusAccessoryView(store: store, record: record, openPrinter: openPrinter)
            } else if showsPrint, placement != .inline {
                printBesideDemo
            } else {
                Spacer(minLength: Tokens.Spacing.s)
            }
            if let demo {
                exitButton(demo)
            }
        }
    }

    /// The print beside the capsule and Exit, where the full status has no room: the printer
    /// and how far along, as the status says it inline. Pause and Resume stay on Printer.
    private var printBesideDemo: some View {
        let state = store.snapshot.job?.state
        return Button(action: openPrinter) {
            AccessoryStatus(systemImage: record?.touch.symbol ?? "printer.fill",
                            title: Text(record?.name ?? PrintAccessoryText.file(store.snapshot)),
                            detail: Text(PrintStatusAccessoryText.inline(state: state, progress: store.progress)),
                            progress: state == .complete ? nil : store.progress,
                            attention: AccessoryStatus.Attention(change: state == .complete ? 1 : 0, ongoing: state == .printing))
                .contentTransition(.numericText(value: store.progress ?? 0))
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PrintAccessoryText.spoken(store.snapshot, progress: store.progress, timeLeft: store.timeLeft,
                                                      paused: store.isPaused))
        .accessibilityHint(Text("Opens Printer"))
        .accessibilityIdentifier("printer.accessory")
    }

    private var demoLabel: some View {
        Label {
            Text("Demo", tableName: "Shared", comment: "The tab bar's accessory: says demo mode is on")
        } icon: {
            Image(systemName: "play.rectangle.fill")
        }
        .labelStyle(CapsuleLabelStyle(.accent, size: .small))
        .fixedSize()
        // The bar has a fixed height: the capsule stops growing at the largest non-accessibility
        // size, and a long press shows it full size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Demo Mode Is On", tableName: "Shared", comment: "VoiceOver: the tab bar's Demo capsule"))
        .accessibilityShowsLargeContentViewer {
            Label { Text("Demo", tableName: "Shared", comment: "The tab bar's accessory: says demo mode is on") }
                icon: { Image(systemName: "play.rectangle.fill") }
        }
        .accessibilityIdentifier("shell.demo-label")
    }

    private func exitButton(_ demo: DemoMode) -> some View {
        Button {
            confirmsExit = true
        } label: {
            Text("Exit", tableName: "Shared", comment: "The tab bar's accessory: leaves demo mode, after asking")
        }
        .font(.subheadline.weight(.semibold))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
        .contentShape(.rect)
        .padding(.trailing, Tokens.Spacing.m)
        .accessibilityLabel(Text("Exit Demo Mode", tableName: "Shared",
                                 comment: "Leaves demo mode: Exit's spoken name, and the button in its question"))
        .accessibilityIdentifier("shell.demo-exit")
        .confirmationDialog(Text("Exit Demo Mode?", tableName: "Shared", comment: "Exit's question: leaving demo mode"),
                            isPresented: $confirmsExit, titleVisibility: .visible) {
            Button {
                demo.isOn = false
            } label: {
                Text("Exit Demo Mode", tableName: "Shared",
                     comment: "Leaves demo mode: Exit's spoken name, and the button in its question")
            }
            .accessibilityIdentifier("shell.demo-exit-confirm")
        } message: {
            Text("The sample projects and the simulated printer go away, and your own printers and projects come back.",
                 tableName: "Shared", comment: "Exit's question: what leaving demo mode does")
        }
    }
}

#if DEBUG
/// The accessory under a one-tab bar, in demo mode with the simulated printer printing, as the
/// app has it: expanded above the bar, at the compact class and an accessibility size.
private struct ShellAccessoryPreview: View {
    var showsPrint = true
    @State private var store: PrinterStore = {
        let store = PrinterStore()
        store.attach(DemoPrinter(), address: "")
        return store
    }()
    @State private var demo = DemoMode(defaults: UserDefaults(suiteName: "shell-accessory-preview") ?? .standard, arguments: [])

    var body: some View {
        TabView {
            Tab("Library", systemImage: "books.vertical") { Color.clear }
            Tab("Printer", systemImage: "printer") { Color.clear }
        }
        .statusAccessory {
            ShellAccessoryView(store: store, record: DemoMode.printerRecord, showsPrint: showsPrint, demo: demo) {}
        }
    }
}

#Preview("Demo with a print") { ShellAccessoryPreview() }
#Preview("Demo on Printer") { ShellAccessoryPreview(showsPrint: false) }
#Preview("Demo · AX5") { ShellAccessoryPreview().dynamicTypeSize(.accessibility5) }
#Preview("Demo · iPad") { ShellAccessoryPreview().environment(\.horizontalSizeClass, .regular) }
#endif
