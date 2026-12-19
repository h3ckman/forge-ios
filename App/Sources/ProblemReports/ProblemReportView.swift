// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import ForgeUI
import MessageUI
import SwiftUI

/// One problem, as a settings page: what happened, what Thingforge was doing, the top of the
/// stack, the raw report behind a disclosure with what's sent, then Send, Email and Delete.
/// Sending is always the person's action: the share sheet, or Mail to Thingforge's support
/// address with the report attached.
struct ProblemReportView: View {
    let model: ProblemReports
    /// The same problem's reports, newest first.
    let reports: [ProblemReport]
    @State private var showingRaw = false
    @State private var composingMail = false
    @State private var confirmingDelete = false
    @Environment(\.dismiss) private var dismiss

    private var report: ProblemReport { reports[0] }

    var body: some View {
        Form {
            summary
            context
            frames
            raw
            actions
        }
        .navigationTitle(ProblemReportText.kind(report.diagnostic.kind))
        .navigationBarTitleDisplayMode(.inline)
        .task { for r in reports { await model.markSeen(r) } }
        .sheet(isPresented: $composingMail) {
            MailComposer(report: report, to: ProblemReportDetailView.supportAddress) { sent in
                if sent { Task { await model.markSent(report) } }
            }
            .ignoresSafeArea()
        }
        .accessibilityIdentifier("problem-report")
    }

    private var summary: some View {
        Section {
            IconTileRow(Text(ProblemReportText.title(report.summary)), systemImage: ProblemReportText.symbol(report.diagnostic.kind),
                        color: ProblemReportRowView.color(report.diagnostic.kind))
            if let cause = report.summary.cause { Text(ProblemReportText.cause(cause)) }
            LabeledContent("When") {
                Text(report.occurredAt ?? report.receivedAt, format: .dateTime.day().month().year().hour().minute())
            }
            if reports.count > 1 {
                LabeledContent("Times", value: reports.count.formatted())
            }
            if let seconds = report.summary.duration {
                LabeledContent(report.diagnostic.kind == .cpuException ? "Processor Time" : "Duration",
                               value: ProblemReportText.duration(seconds))
            }
            if let bytes = report.summary.bytesWritten {
                LabeledContent("Written", value: ProblemReportText.bytes(bytes))
            }
            if let name = report.summary.crashName {
                LabeledContent("Exception") { Text(verbatim: name).monospaced() }
            }
        }
    }

    private var context: some View {
        Section("What Thingforge Was Doing") {
            if let screen = report.context?.screen {
                LabeledContent("Screen", value: ProblemReportText.screenName(screen))
            }
            if let connector = report.context?.connector {
                LabeledContent("Printer Connection", value: ProblemReportText.connectorName(connector))
            }
            if let demo = report.context?.demoMode, demo {
                LabeledContent("Demo Mode", value: String(localized: "On"))
            }
            LabeledContent("Version") { Text(verbatim: version) }
            if let device = report.diagnostic.metadata.deviceType ?? report.context?.deviceModel {
                LabeledContent("Device") { Text(verbatim: device) }
            }
            if let os = report.diagnostic.metadata.osVersion ?? report.context?.osVersion {
                LabeledContent("System") { Text(verbatim: os) }
            }
        }
    }

    @ViewBuilder private var frames: some View {
        if !report.diagnostic.topFrames.isEmpty {
            Section {
                ForEach(Array(report.diagnostic.topFrames.prefix(8).enumerated()), id: \.offset) { i, frame in
                    let own = report.context?.isOwnBinary(frame.binaryUUID) == true
                    LabeledContent {
                        Text(verbatim: report.diagnostic.offset(of: frame).map { "+0x" + String($0, radix: 16) } ?? "")
                    } label: {
                        Text(verbatim: "\(i)  \(frame.binaryName ?? "?")").fontWeight(own ? .semibold : .regular)
                    }
                    .font(.footnote.monospaced())
                }
            } header: {
                Text("Where It Happened")
            } footer: {
                Text("Signature \(report.signature.value). Thingforge's developers turn these into function names with the build's symbols.")
            }
        }
    }

    private var raw: some View {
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
    }

    private var actions: some View {
        Section {
            ShareLink(item: ProblemReportFile(report: report), preview: SharePreview(report.fileName)) {
                Label("Send Report…", systemImage: "square.and.arrow.up")
            }
            .accessibilityIdentifier("problem-report.send")
            if MFMailComposeViewController.canSendMail() {
                Button("Email to Thingforge", systemImage: "envelope") { composingMail = true }
                    .accessibilityIdentifier("problem-report.email")
            }
            Button("Delete", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                .accessibilityIdentifier("problem-report.delete")
                .confirmationDialog("Delete this report?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                    Button(reports.count > 1 ? "Delete \(reports.count) Reports" : "Delete", role: .destructive) {
                        Task {
                            for r in reports { await model.delete(r) }
                            dismiss()
                        }
                    }
                }
        } footer: {
            if let sent = report.sentAt {
                Text("Sent \(sent.formatted(.dateTime.day().month().hour().minute())).")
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

#if DEBUG
#Preview("Report · compact") {
    NavigationStack { ProblemReportView(model: .shared, reports: [ProblemReportSamples.reports()[0]]) }
}
#Preview("Report · expanded") {
    NavigationStack { ProblemReportView(model: .shared, reports: [ProblemReportSamples.reports()[0]]) }
        .environment(\.horizontalSizeClass, .regular)
}
#Preview("Report · AX5") {
    NavigationStack { ProblemReportView(model: .shared, reports: [ProblemReportSamples.reports()[0]]) }
        .dynamicTypeSize(.accessibility5)
}
#endif
