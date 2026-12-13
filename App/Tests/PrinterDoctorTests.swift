// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import Testing
import PrinterDoctor
import PrinterKit
@testable import Forge

/// The printer doctor in the Printer tab, on the preview printer whose last print Klipper
/// stopped after a hotend glitch: the real checks run on its made-up log.
@Suite("Printer doctor in the app", .serialized) @MainActor struct PrinterDoctorAppTests {
    @Test("Connecting runs the checks; the last job ended from a sensor fault")
    func checksRunOnConnect() async throws {
        let store = await PrinterStore.doctorPreview()
        #expect(store.doctor.phase == .ready)
        let diagnosis = try #require(store.doctor.diagnosis)
        #expect(diagnosis.health == .problem)
        let last = try #require(diagnosis.lastJob)
        #expect(last.isSensorFault)
        #expect(last.precedingGlitch?.from == 197.2)
        #expect(store.doctor.logs.map(\.name).sorted() == ["klippy.log", "moonraker.log"])
        #expect(store.doctor.levels["klippy.log"]?.count == store.doctor.logs.first { $0.name == "klippy.log" }?.lines.count)
    }

    @Test("The preview printer comes only from the launch argument")
    func previewLaunchArgument() {
        #expect(DoctorPreviewLaunch.megabytes(in: ["Forge", "-doctor.previewKlippyMB", "80"]) == 80)
        #expect(DoctorPreviewLaunch.megabytes(in: ["Forge"]) == 0)
        #expect(DoctorPreviewLaunch.megabytes(in: ["Forge", "-doctor.previewKlippyMB"]) == 0)
        #expect(DoctorPreviewLaunch.megabytes(in: ["Forge", "-doctor.previewKlippyMB", "lots"]) == 0)
    }

    @Test("The job summary shows for the stopped job; the preflight warns before the next")
    func summaryAndPreflight() async throws {
        let store = await PrinterStore.doctorPreview()
        let job = try #require(JobSummaryCard.job(for: store))
        #expect(job.file == DoctorPreviewData.file)
        let preflight = store.preflight(machine: nil, hardware: nil, requirements: PrintRequirements())
        let health = try #require(preflight.checks.first { $0.id == .printerHealth })
        guard case .warning(.health(let concerns)) = health.outcome else {
            Issue.record("expected a health warning, got \(health.outcome)")
            return
        }
        #expect(concerns.contains(.lastJobEndedBySensorFault(.nozzle(0))))
        #expect(preflight.needsPerson.contains(.printerHealth))
    }

    @Test("Disconnecting forgets the findings")
    func reset() async {
        let store = await PrinterStore.doctorPreview()
        await store.disconnect()
        #expect(store.doctor.phase == .unavailable)
        #expect(store.doctor.diagnosis == nil)
        #expect(store.preflight(machine: nil, hardware: nil, requirements: PrintRequirements()).checks.allSatisfy { $0.id != .printerHealth })
    }

    @Test("A printer without logs or history shows no health card")
    func unavailable() async {
        let store = PrinterStore()
        store.attach(PreviewFullPrinter(), address: "printer.local")
        for _ in 0..<100 where store.link != .connected { try? await Task.sleep(for: .milliseconds(10)) }
        #expect(store.link == .connected)
        #expect(store.doctor.phase == .unavailable)
        #expect(JobSummaryCard.job(for: store) == nil)
    }

    @Test("The story says what happened, with the evidence's numbers")
    func wording() async throws {
        let store = await PrinterStore.doctorPreview()
        let last = try #require(store.doctor.diagnosis?.lastJob)
        let story = DoctorText.story(last)
        #expect(story.contains("Extrude below minimum temp"))
        #expect(story.contains("197°C"))
        #expect(story.contains("170°C"))
        #expect(story.contains("CANCEL_PRINT"))
        #expect(DoctorText.jobTitle(last) == "Last print stopped by a sensor glitch")
        #expect(DoctorText.nextStep(last)?.contains("thermistor") == true)
        #expect(DoctorText.concern(.connectionUnstable).isEmpty == false)
    }

    // MARK: Snapshots

    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let size: CGSize
        let regular: Bool
        var layout: WorkspaceLayout
        var accessibilityText = false
        var testDescription: String { name }
    }

    nonisolated static let cases: [Case] = [
        Case(name: "printer-doctor-compact", size: CGSize(width: 393, height: 852), regular: false, layout: .compact),
        Case(name: "printer-doctor-medium", size: CGSize(width: 744, height: 1133), regular: true, layout: .medium),
        Case(name: "printer-doctor-expanded", size: CGSize(width: 1180, height: 820), regular: true, layout: .expanded),
        Case(name: "printer-doctor-large", size: CGSize(width: 1366, height: 1024), regular: true, layout: .large),
        Case(name: "printer-doctor-compact-ax-text", size: CGSize(width: 393, height: 852), regular: false, layout: .compact, accessibilityText: true),
    ]

    @Test("The Printer tab with the doctor's cards", arguments: cases)
    func dashboard(_ c: Case) async throws {
        let store = await PrinterStore.doctorPreview()
        let view = NavigationStack { PrinterDashboard(store: store).navigationTitle("Printer") }
            .environment(\.workspaceLayout, c.layout)
            .environment(\.dynamicTypeSize, c.accessibilityText ? .accessibility3 : .large)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: c.name)
    }

    @Test("The log viewer at the job's evidence", arguments: [cases[0], cases[2]])
    func logViewer(_ c: Case) async throws {
        let store = await PrinterStore.doctorPreview()
        let evidence = store.doctor.diagnosis?.lastJob?.jobID.flatMap { store.doctor.diagnosis?.jobEvidence[$0]?.first }
        let view = NavigationStack { LogViewer(doctor: store.doctor, highlight: evidence) }
            .environment(\.workspaceLayout, c.layout)
        let image = try await WorkspaceSnapshotTests.render(view, size: c.size, regular: c.regular)
        try WorkspaceSnapshotTests.assertSnapshot(image, named: c.name.replacingOccurrences(of: "printer-doctor", with: "printer-log"))
    }
}
