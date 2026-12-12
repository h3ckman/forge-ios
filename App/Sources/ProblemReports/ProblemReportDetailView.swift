// SPDX-License-Identifier: AGPL-3.0-only
import CoreTransferable
import Diagnostics
import MessageUI
import SwiftUI
import UniformTypeIdentifiers

/// One problem: what happened, what the app was doing, the top of the stack, the raw report
/// behind a disclosure, and Send. Sending is always the person's action: the share sheet, or
/// Mail to Thingforge's support address with the report attached.
struct ProblemReportDetailView: View {
    let model: ProblemReports
    /// The same problem's reports, newest first.
    let reports: [ProblemReport]
    @State private var showingRaw = false
    @State private var composingMail = false
    @State private var confirmingDelete = false
    @Environment(\.dismiss) private var dismiss

    private var report: ProblemReport { reports[0] }

    static let supportAddress = "support@thingforge.app"

    var body: some View {
        Form {
            Section {
                Label {
                    Text(ProblemReportText.title(report.summary)).font(.headline)
                } icon: {
                    Image(systemName: ProblemReportText.symbol(report.diagnostic.kind))
                        .foregroundStyle(report.diagnostic.kind == .crash ? .red : .orange)
                }
                if let cause = report.summary.cause { Text(ProblemReportText.cause(cause)) }
                LabeledContent("When") {
                    Text(report.occurredAt ?? report.receivedAt, format: .dateTime.day().month().year().hour().minute())
                }
                if reports.count > 1 {
                    LabeledContent("Times", value: reports.count.formatted())
                }
                if let seconds = report.summary.duration {
                    LabeledContent(report.diagnostic.kind == .cpuException ? "Processor time" : "Duration",
                                   value: ProblemReportText.duration(seconds))
                }
                if let bytes = report.summary.bytesWritten {
                    LabeledContent("Written", value: ProblemReportText.bytes(bytes))
                }
                if let name = report.summary.crashName {
                    LabeledContent("Exception") { Text(verbatim: name).monospaced() }
                }
            }

            Section("What Thingforge Was Doing") {
                if let screen = report.context?.screen {
                    LabeledContent("Screen", value: ProblemReportText.screenName(screen))
                }
                if let connector = report.context?.connector {
                    LabeledContent("Printer connection", value: ProblemReportText.connectorName(connector))
                }
                if let demo = report.context?.demoMode, demo {
                    LabeledContent("Demo mode", value: String(localized: "On"))
                }
                LabeledContent("Version") { Text(verbatim: version) }
                if let device = report.diagnostic.metadata.deviceType ?? report.context?.deviceModel {
                    LabeledContent("Device") { Text(verbatim: device) }
                }
                if let os = report.diagnostic.metadata.osVersion ?? report.context?.osVersion {
                    LabeledContent("System") { Text(verbatim: os) }
                }
            }

            if !report.diagnostic.topFrames.isEmpty {
                Section {
                    ForEach(Array(report.diagnostic.topFrames.prefix(8).enumerated()), id: \.offset) { i, frame in
                        let own = report.context?.isOwnBinary(frame.binaryUUID) == true
                        HStack {
                            Text(verbatim: "\(i)").foregroundStyle(.secondary).frame(minWidth: 20, alignment: .leading)
                            Text(verbatim: frame.binaryName ?? "?").fontWeight(own ? .semibold : .regular)
                            Spacer()
                            Text(verbatim: report.diagnostic.offset(of: frame).map { "+0x" + String($0, radix: 16) } ?? "")
                                .foregroundStyle(.secondary)
                        }
                        .font(.footnote.monospaced())
                    }
                } header: {
                    Text("Where It Happened")
                } footer: {
                    Text("Signature \(report.signature.value). Thingforge's developers turn these into function names with the build's symbols.")
                }
            }

            Section {
                DisclosureGroup("Raw Report", isExpanded: $showingRaw) {
                    if showingRaw {
                        Text(verbatim: rawText)
                            .font(.caption2.monospaced())
                            .textSelection(.enabled)
                    }
                }
            } footer: {
                Text("This is everything that's sent: what iOS reported, the app's version, your device model and system version, and which screen was open. Never your files, projects, printers or anything you typed.")
            }

            Section {
                ShareLink(item: ProblemReportFile(report: report), preview: SharePreview(report.fileName)) {
                    Label("Send Report…", systemImage: "square.and.arrow.up")
                }
                if MFMailComposeViewController.canSendMail() {
                    Button("Email to Thingforge", systemImage: "envelope") { composingMail = true }
                }
                Button("Delete", systemImage: "trash", role: .destructive) { confirmingDelete = true }
            } footer: {
                if let sent = report.sentAt {
                    Text("Sent \(sent.formatted(.dateTime.day().month().hour().minute())).")
                }
            }
        }
        .navigationTitle(ProblemReportText.kind(report.diagnostic.kind))
        .navigationBarTitleDisplayMode(.inline)
        .task { for r in reports { await model.markSeen(r) } }
        .sheet(isPresented: $composingMail) {
            MailComposer(report: report, to: Self.supportAddress) { sent in
                if sent { Task { await model.markSent(report) } }
            }
            .ignoresSafeArea()
        }
        .confirmationDialog("Delete this report?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button(reports.count > 1 ? "Delete \(reports.count) Reports" : "Delete", role: .destructive) {
                Task {
                    for r in reports { await model.delete(r) }
                    dismiss()
                }
            }
        }
    }

    private var version: String {
        let v = report.diagnostic.metadata.appVersion.flatMap { $0.isEmpty ? nil : $0 } ?? report.context?.appVersion ?? "–"
        let b = report.diagnostic.metadata.appBuild.flatMap { $0.isEmpty ? nil : $0 } ?? report.context?.appBuild
        return b.map { "\(v) (\($0))" } ?? v
    }

    /// Long reports are cut for display; the file sent is always whole.
    private var rawText: String {
        let text = report.diagnostic.raw.prettyPrinted()
        let limit = 60_000
        guard text.count > limit else { return text }
        return String(text.prefix(limit)) + "\n…"
    }
}

/// A report as the file the share sheet sends: `Thingforge-crash-2026-12-12-1a2b3c4d.json`.
struct ProblemReportFile: Transferable {
    let report: ProblemReport

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.report.fileName)
            try file.report.exportData().write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

/// Mail with the report attached and its plain text as the body. The person sees and sends it.
struct MailComposer: UIViewControllerRepresentable {
    let report: ProblemReport
    let to: String
    let finished: (Bool) -> Void

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let mail = MFMailComposeViewController()
        mail.mailComposeDelegate = context.coordinator
        mail.setToRecipients([to])
        mail.setSubject(String(localized: "Thingforge problem report \(report.signature.value)"))
        mail.setMessageBody(report.plainText, isHTML: false)
        if let data = try? report.exportData() {
            mail.addAttachmentData(data, mimeType: "application/json", fileName: report.fileName)
        }
        return mail
    }

    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(finished: finished) }

    // Mail calls its delegate on the main thread.
    @MainActor final class Coordinator: NSObject, @preconcurrency MFMailComposeViewControllerDelegate {
        let finished: (Bool) -> Void
        init(finished: @escaping (Bool) -> Void) { self.finished = finished }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            finished(result == .sent)
            controller.dismiss(animated: true)
        }
    }
}

/// After a crash, when the person turned on "Offer to Send After a Crash": the report, with
/// Send and Not Now. Nothing goes unless they send it.
struct ProblemReportOfferSheet: View {
    let report: ProblemReport
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ProblemReportDetailView(model: .shared, reports: [report])
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Not Now") { dismiss() } }
                }
        }
        .presentationDetents([.medium, .large])
    }
}
