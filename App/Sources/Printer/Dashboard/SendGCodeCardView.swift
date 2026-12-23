// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// Send G-code anywhere: share it (AirDrop, Messages…), save it to Files or an SD card in a
/// USB-C reader, or upload it to the connected printer when it takes files (Upload Only).
/// Starting a print goes only through the preflight (D-17). The actions go by weight (UI-23):
/// Upload and Print is the one filled button, and they stack when the row doesn't fit.
struct SendGCodeCardView: View {
    let store: PrinterStore
    let sending: GCodeSending
    /// Opens the file picker for G-code.
    let chooseFile: () -> Void
    /// Opens the folder picker for Save to Files or SD Card.
    let chooseFolder: () -> Void
    /// Opens the preflight for Upload and Print.
    let preflight: () -> Void

    var body: some View {
        GroupBox {
            if let staged = sending.staged {
                Label(staged.lastPathComponent, systemImage: "doc").lineLimit(1)
                ViewThatFits(in: .horizontal) {
                    HStack { actions(staged) }
                    VStack(alignment: .leading) { actions(staged) }
                }
            } else {
                Text(canSend
                     ? "Share a G-code file, save it to Files or an SD card, or upload it to the printer."
                     : "Share a G-code file, or save it to Files or an SD card in a USB-C reader.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Button(sending.staged == nil ? "Choose G-code…" : "Choose Another…", systemImage: "doc.badge.plus", action: chooseFile)
                .actionButton(.secondary)
                .accessibilityIdentifier("printer.send.choose")
            if let status = sending.status {
                Text(status).font(.callout).foregroundStyle(.secondary)
            }
        } label: {
            Label("Send G-code", systemImage: "paperplane").accessibilityAddTraits(.isHeader)
        }
        .groupBoxStyle(.card())
        .disabled(sending.working)
        .accessibilityIdentifier("printer.send")
    }

    @ViewBuilder private func actions(_ staged: URL) -> some View {
        if canSend, store.canUploadAndPrint {
            Button("Upload and Print…", systemImage: "play.fill", action: preflight)
                .actionButton(.primary)
                .disabled(store.link != .connected)
                .accessibilityIdentifier("printer.send.print")
        }
        if canSend {
            Button("Upload Only", systemImage: "arrow.up.doc") { Task { await sending.send(to: store) } }
                .actionButton(.secondary)
                .disabled(store.link != .connected)
        }
        Button("Save to Files or SD Card…", systemImage: "sdcard", action: chooseFolder)
            .actionButton(.secondary)
        ShareLink(item: staged) { Label("Share", systemImage: "square.and.arrow.up") }
            .actionButton(.secondary)
    }

    private var canSend: Bool { GCodeSending.canSend(to: store) }
}
