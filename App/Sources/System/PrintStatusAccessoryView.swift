// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The print in the tab bar's accessory (UI-6), as Music's mini player: the printer's symbol
/// with a progress ring, its name, how far along and the time left, and Pause or Resume beside
/// it. A tap opens Printer. Inline beside the minimized bar it keeps the symbol and the percent.
struct PrintStatusAccessoryView: View {
    let store: PrinterStore
    let record: PrinterRecord?
    var openPrinter: () -> Void

    var body: some View {
        let state = store.snapshot.job?.state
        HStack(spacing: 0) {
            Button(action: openPrinter) {
                AccessoryStatus(systemImage: record?.touch.symbol ?? "printer.fill",
                                title: Text(record?.name ?? PrintAccessoryText.file(store.snapshot)),
                                detail: Text(PrintStatusAccessoryText.detail(state: state, progress: store.progress,
                                                                             timeLeft: store.timeLeft)),
                                inlineDetail: Text(PrintStatusAccessoryText.inline(state: state, progress: store.progress)),
                                progress: state == .complete ? nil : store.progress,
                                attention: AccessoryStatus.Attention(change: state == .complete ? 1 : 0,
                                                                     ongoing: state == .printing))
                    .contentTransition(.numericText(value: store.progress ?? 0))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(PrintAccessoryText.spoken(store.snapshot, progress: store.progress, timeLeft: store.timeLeft,
                                                          paused: store.isPaused))
            .accessibilityHint(Text("Opens Printer"))
            .accessibilityIdentifier("printer.accessory")
            if store.can(.jobControlling), store.hasJob {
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
                .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                .contentShape(.rect)
                .padding(.trailing, Tokens.Spacing.s)
                .accessibilityIdentifier("printer.accessory.pause")
            }
        }
        // The bar has a fixed height: larger text would clip, so it stops growing at the
        // largest non-accessibility size and a long press shows it full size instead.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityShowsLargeContentViewer {
            Label(PrintAccessoryText.spoken(store.snapshot, progress: store.progress, timeLeft: store.timeLeft, paused: store.isPaused),
                  systemImage: record?.touch.symbol ?? "printer.fill")
        }
        .sensoryFeedback(.success, trigger: state == .complete) { _, done in done }
    }
}
