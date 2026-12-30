// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import Foundation
import PrinterKit
import SlicerKit
import SwiftUI
import Testing
import UIKit
import ForgeUI
@testable import Forge

@MainActor
private func freshModel(defaults: UserDefaults? = nil) -> ProblemReports {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("problems-\(UUID().uuidString)")
    let suite = defaults ?? UserDefaults(suiteName: "problems-\(UUID().uuidString)")!
    return ProblemReports(store: ReportStore(directory: folder), defaults: suite)
}

@Suite("Problem reports", .serialized) @MainActor
struct ProblemReportsTests {
    /// The app's context, built the way the app builds it, holds nothing a person named.
    @Test("The context the app records has no printer, project or file names, addresses or keys")
    func contextPrivacy() async throws {
        let model = freshModel()
        let record = PrinterRecord(name: "Alex's Ender 3", connection: .init(connector: .moonraker, address: "http://192.0.2.10:7125"))
        await model.describeApp(engineVersion: { "2.5.3" })
        for tab in [RootView.Section.discover, .create, .projects, .printer, .search] { model.showing(ReportContextTags.screen(tab)) }
        model.showing(ReportContextTags.screen(WorkspaceModel.Mode.prepare))
        model.update { context in
            context.connector = ReportContextTags.connector(record.connection.connector)
            for choice in AIProviderChoice.allCases { context.setSwitch(ReportContextTags.ai(choice), choice == .claude) }
            context.demoMode = true
        }
        // Recording happens off the main actor; wait for the last one.
        for _ in 0..<100 where await model.store.contextTimeline().entries.last?.demoMode != true { try await Task.sleep(for: .milliseconds(10)) }
        let file = model.store.directory.appendingPathComponent("context.json")
        let text = try String(contentsOf: file, encoding: .utf8)
        for personal in [record.name, "192.0.2.10", "7125", "Ender", "Benchy", "/Users/", "/var/mobile", "Documents", "sk-ant"] {
            #expect(!text.contains(personal), "\(personal)")
        }
        let context = try #require(await model.store.contextTimeline().entries.last)
        #expect(context.screen == ContextTag("prepare"))
        #expect(context.connector == ContextTag("moonraker"))
        #expect(context.switches["ai.claude"] == true)
        #expect(context.components["orca"] == "2.5.3")
        #expect(context.deviceModel != nil)
        #expect(context.osVersion?.contains("OS") == true)
        #expect(context.appBinaryUUID != nil)
        #expect(context.ownBinaries.contains { $0.uuid == context.appBinaryUUID })
    }

    @Test("The context names the slicer that was used, and its version")
    func slicerUsed() {
        let model = freshModel()
        let slicers = [SlicerChoiceTests.orca, SlicerChoiceTests.prusa]
        model.slicing(with: slicers[1], of: slicers)
        #expect(model.context.switches["slicer.prusaslicer"] == true)
        #expect(model.context.switches["slicer.orcaslicer"] == false)
        #expect(model.context.components["slicer.prusaslicer"] == "1.0")
        model.slicing(with: slicers[0], of: slicers)
        #expect(model.context.switches["slicer.prusaslicer"] == false)
        #expect(model.context.switches["slicer.orcaslicer"] == true)
    }

    @Test("The context says which slicer couldn't be read, and what went wrong")
    func slicerUnreadable() async {
        let model = freshModel()
        let slicers = SlicerChoiceTests.slicers(unreadable: "prusaslicer")
        let plate = await SlicerChoiceTests.plate(slicers: slicers)
        model.read(slicers, without: plate.unreadableSlicers)
        #expect(model.context.switches["slicer.prusaslicer.unreadable"] == true)
        #expect(model.context.switches["slicer.orcaslicer.unreadable"] == false)
        #expect(model.context.switches["unreadable.other"] == true)
        #expect(model.context.switches["unreadable.engine"] == false)

        model.read(slicers, without: [])
        #expect(model.context.switches.filter { $0.key.contains("unreadable") }.values.allSatisfy { !$0 })
    }

    @Test("What went wrong with a slicer's profiles, by kind", arguments: [
        (SlicingSession.Error.engineUnavailable(.missingResources), UnreadableSlicer.Problem.unavailable),
        (SlicingSession.Error.engine(message: "no profile folder"), .engine),
        (WorkspaceModel.ProfilesError.none, .empty),
        (CocoaError(.fileReadCorruptFile), .other),
    ] as [(any Error, UnreadableSlicer.Problem)])
    func unreadableProblem(error: any Error, problem: UnreadableSlicer.Problem) {
        #expect(UnreadableSlicer.Problem(error) == problem)
    }

    /// The Library tab is tagged `library`, and reports from earlier versions that say
    /// `projects` read as Library too.
    @Test func libraryTabTag() {
        let tag = ReportContextTags.screen(RootView.Section.projects)
        #expect(tag == ContextTag("library"))
        #expect(ProblemReportText.screenName(tag) == "Library")
        #expect(ProblemReportText.screenName(ContextTag("projects")) == "Library")
    }

    @Test("Summaries in words, from the String Catalog")
    func text() {
        let reports = ProblemReportSamples.reports()
        let hang = try! #require(reports.first { $0.diagnostic.kind == .hang })
        let title = ProblemReportText.title(hang.summary)
        #expect(title.hasPrefix("Thingforge stopped responding for 4.2"))
        #expect(title.hasSuffix("on Prepare"))
        let crash = try! #require(reports.first { $0.diagnostic.kind == .crash })
        #expect(ProblemReportText.title(crash.summary) == "Thingforge quit unexpectedly on Prepare")
        #expect(crash.summary.cause == .swiftTrap)
        #expect(crash.summary.inOwnCode == true)
    }

    @Test("Nothing is offered after a crash unless the person turned it on; simulated payloads never")
    func offer() async throws {
        let model = freshModel()
        #expect(model.offersToSendAfterCrash == false)
        await ProblemReportSamples.add(to: model, at: Date(timeIntervalSince1970: 1_796_982_067))
        #expect(model.reports.count == 2)
        #expect(model.offer == nil)

        model.offersToSendAfterCrash = true
        await ProblemReportSamples.add(to: model, at: Date(timeIntervalSince1970: 1_796_990_000))
        #expect(model.offer?.diagnostic.kind == .crash)
        #expect(model.reports.count == 4)
        #expect(ProblemReportsView.groups(model.reports).count == 2)

        model.offer = nil
        let simulated = try #require(DiagnosticPayload(jsonData: Data(#"{"timeStampEnd":"2026-12-12 10:00:00 +0000","crashDiagnostics":[{"callStackTree":{"callStacks":[{"threadAttributed":true,"callStackRootFrames":[{"binaryName":"testBinaryName","binaryUUID":"CDB53DDB-2337-4933-B62F-4356E6174AF0","offsetIntoBinaryTextSegment":123,"address":74565}]}]},"diagnosticMetaData":{"signal":11}}]}"#.utf8)))
        await model.receive(simulated)
        #expect(model.offer == nil)
    }

    @Test("Seen, sent and deleted reports")
    func editing() async throws {
        let model = freshModel()
        await ProblemReportSamples.add(to: model)
        #expect(model.unseenCount == 2)
        let first = try #require(model.reports.first)
        await model.markSeen(first)
        #expect(model.unseenCount == 1)
        await model.markSent(first)
        #expect(model.reports.first { $0.id == first.id }?.sentAt != nil)
        await model.delete(first)
        #expect(model.reports.count == 1)
        await model.deleteAll()
        #expect(model.reports.isEmpty)
    }

    @Test("The file people send decodes back and carries the summary in English")
    func exportFile() throws {
        let report = try #require(ProblemReportSamples.reports().first)
        let data = try report.exportData()
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["title"] as? String == report.summary.english)
        #expect((json["signature"] as? [String: Any])?["value"] as? String == report.signature.value)
        #expect(try ProblemReport.decode(data) == report)
        #expect(report.fileName.hasPrefix("Thingforge-crash-2026-12-11-"))
    }
}

/// Problem reports (forge D-25; `docs/ui/snapshot-tests.md`): the list, the empty list and a crash's
/// detail. References are `Snapshots/problem-reports-*.png`.
@Suite("Problem reports snapshots", .serialized) @MainActor
struct ProblemReportsSnapshotTests {
    private func snapshot(_ view: some View, _ c: Snapshot.Layout, _ name: String) async throws {
        let view = view
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            .environment(\.locale, Locale(identifier: "en_US"))
        let image = try await AppSnapshot.render(view, in: c)
        try AppSnapshot.assert(image, named: "problem-reports-\(name)-\(c.name)")
    }

    private func sampleModel() async -> ProblemReports {
        let model = freshModel()
        await model.store.record(ProblemReportSamples.context(at: Date(timeIntervalSince1970: 1_796_982_000)))
        _ = try? await model.store.add(DiagnosticPayload(jsonData: ProblemReportSamples.payloadJSON(end: Date(timeIntervalSince1970: 1_796_982_067)))!,
                                       receivedAt: Date(timeIntervalSince1970: 1_796_985_667))
        try? await model.store.add(MetricSummary(jsonData: Data(Self.metrics.utf8))!, receivedAt: Date(timeIntervalSince1970: 1_796_990_000))
        await model.reload()
        return model
    }

    static let metrics = #"""
    {"timeStampBegin":"2026-12-10 00:00:00 +0000","timeStampEnd":"2026-12-10 23:59:00 +0000","metaData":{"appBuildVersion":"42"},
     "applicationLaunchMetrics":{"histogrammedTimeToFirstDrawKey":{"histogramValue":{"0":{"bucketCount":10,"bucketStart":"400 ms","bucketEnd":"500 ms"},"1":{"bucketCount":2,"bucketStart":"1,500 ms","bucketEnd":"1,600 ms"}}}},
     "signpostMetrics":[{"signpostName":"slice.run","signpostCategory":"slicing","totalSignpostCount":6,"signpostIntervalData":{"histogrammedSignpostDurations":{"histogramValue":{"0":{"bucketCount":6,"bucketStart":"4,000 ms","bucketEnd":"5,000 ms"}}}}}]}
    """#

    @Test("The list", arguments: Snapshot.Layout.screen)
    func list(_ c: Snapshot.Layout) async throws {
        let model = await sampleModel()
        try await snapshot(NavigationStack { ProblemReportsView(model: model) }, c, "list")
    }

    @Test("No reports", arguments: Snapshot.Layout.screen)
    func empty(_ c: Snapshot.Layout) async throws {
        let model = freshModel()
        await model.reload()
        try await snapshot(NavigationStack { ProblemReportsView(model: model) }, c, "empty")
    }

    @Test("A crash's detail", arguments: Snapshot.Layout.screen)
    func detail(_ c: Snapshot.Layout) async throws {
        let model = await sampleModel()
        let crash = try #require(model.reports.first { $0.diagnostic.kind == .crash })
        try await snapshot(NavigationStack { ProblemReportDetailView(model: model, reports: [crash]) }, c, "detail")
    }
}
