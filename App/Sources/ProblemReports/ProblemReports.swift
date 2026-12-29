// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import Foundation
import Observation
import UIKit

/// The app's side of problem reports (forge D-60): MetricKit's reports come in through the
/// `Diagnostics` package and stay on this device; the person reads them in Settings › Help ›
/// Problem reports and sends one when they choose. Nothing is sent automatically. Works with
/// every other feature absent (D-36).
@MainActor @Observable
final class ProblemReports {
    static let shared = ProblemReports(store: ReportStore(directory: ReportStore.defaultDirectory()))

    let store: ReportStore
    private(set) var reports: [ProblemReport] = []
    private(set) var metrics: [MetricSummary] = []
    private(set) var loaded = false
    /// A crash that arrived since the last launch, offered for sending when
    /// `offersToSendAfterCrash` is on.
    var offer: ProblemReport?

    /// Off by default: with it on, a new crash report is offered for sending at the next
    /// launch. Off, reports only wait in the list.
    var offersToSendAfterCrash: Bool {
        didSet { defaults.set(offersToSendAfterCrash, forKey: Self.offerKey) }
    }

    /// What the app is doing, kept beside each report (never names, paths or typed text).
    private(set) var context = DiagnosticsContext()

    private let defaults: UserDefaults
    private var subscriber: MetricKitSubscriber?
    static let offerKey = "diagnostics.offerAfterCrash"

    init(store: ReportStore, defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
        offersToSendAfterCrash = defaults.bool(forKey: Self.offerKey)
    }

    /// Subscribes to MetricKit. One call into MetricKit on the launch path; reading the app's
    /// binaries, the engine version and the stored reports waits for a utility-priority task.
    func start() {
        guard subscriber == nil else { return }
        // Payloads are decoded on MetricKit's queue, then kept and shown on the main actor.
        let subscriber = MetricKitSubscriber(
            onDiagnostics: { [weak self] data in
                guard let payload = DiagnosticPayload(jsonData: data) else { return }
                Task { @MainActor in await self?.receive(payload) }
            },
            onMetrics: { [weak self] data in
                guard let metrics = MetricSummary(jsonData: data) else { return }
                Task { @MainActor in await self?.receive(metrics) }
            })
        self.subscriber = subscriber
        subscriber.start()
        Task(priority: .utility) { await describeApp() }
    }

    /// Fills in what doesn't change while the app runs, then loads the stored reports.
    func describeApp(engineVersion: @escaping @Sendable () -> String? = { SlicerEngines.orca.descriptor.version }) async {
        let info = Bundle.main.infoDictionary ?? [:]
        let binaries = await Task.detached(priority: .utility) { BinaryImages.own() }.value
        let engine = await Task.detached(priority: .utility) { engineVersion() }.value
        update {
            $0.setApp(version: info["CFBundleShortVersionString"] as? String, build: info["CFBundleVersion"] as? String)
            $0.setBinaries(app: binaries.main, own: binaries.own)
            $0.setDevice(model: Self.deviceModel(), os: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
            $0.setComponent(ContextTag("orca"), version: engine)
        }
        await reload()
    }

    func receive(_ payload: DiagnosticPayload) async {
        let added = (try? await store.add(payload)) ?? []
        await reload()
        if offersToSendAfterCrash, offer == nil, let crash = added.first(where: { $0.diagnostic.kind == .crash && !$0.diagnostic.isSimulated }) {
            offer = crash
        }
    }

    func receive(_ metrics: MetricSummary) async {
        try? await store.add(metrics)
        await reload()
    }

    func reload() async {
        reports = await store.reports()
        metrics = await store.metrics()
        loaded = true
    }

    // MARK: Context

    /// Changes the context and records it, so a report delivered after a crash finds what the
    /// app was doing before it.
    func update(_ change: (inout DiagnosticsContext) -> Void) {
        var next = context
        change(&next)
        next.capturedAt = .now
        guard next.withoutTime != context.withoutTime else { return }
        context = next
        let store = store
        Task(priority: .utility) { await store.record(next) }
    }

    func showing(_ screen: ContextTag?) { update { $0.screen = screen } }

    /// A slice with `slicer`, one of `slicers`, begins: a report says which one was used last.
    func slicing(with slicer: any PlateSlicing, of slicers: [any PlateSlicing]) {
        update { context in
            for other in slicers { context.setSwitch(ReportContextTags.slicer(other.id), other.id == slicer.id) }
            context.setComponent(ReportContextTags.slicer(slicer.id), version: slicer.version)
        }
    }

    /// The plate read the profiles of `slicers`, except those of `unreadable`.
    func read(_ slicers: [any PlateSlicing], without unreadable: [UnreadableSlicer]) {
        update { context in
            for slicer in slicers {
                context.setSwitch(ReportContextTags.unreadableSlicer(slicer.id), unreadable.contains { $0.id == slicer.id })
            }
            for problem in UnreadableSlicer.Problem.allCases {
                context.setSwitch(ReportContextTags.unreadable(problem), unreadable.contains { $0.problem == problem })
            }
        }
    }

    // MARK: Editing

    func markSeen(_ report: ProblemReport) async {
        guard !report.seen else { return }
        var r = report
        r.seen = true
        try? await store.update(r)
        await reload()
    }

    func markSent(_ report: ProblemReport) async {
        var r = report
        r.seen = true
        r.sentAt = .now
        try? await store.update(r)
        await reload()
    }

    func delete(_ report: ProblemReport) async {
        await store.delete(id: report.id)
        await reload()
    }

    func deleteAll() async {
        await store.deleteAll()
        await reload()
    }

    var unseenCount: Int { reports.filter { !$0.seen }.count }

    /// The hardware model ("iPhone18,2"); the simulator reports the model it simulates.
    nonisolated static func deviceModel() -> String? {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        guard size > 0 else { return nil }
        var bytes = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.machine", &bytes, &size, nil, 0)
        return String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}

private extension DiagnosticsContext {
    var withoutTime: DiagnosticsContext {
        var c = self
        c.capturedAt = .distantPast
        return c
    }
}
