// SPDX-License-Identifier: AGPL-3.0-only
import BackgroundTasks
import Foundation
import os

/// Keeps a long slice (or a scan's reconstruction, `Kind.scan`) going when the person leaves
/// the app (forge-ios CLAUDE.md "Slicing", SlicerKit docs/on-device.md).
///
/// - **Background:** each run asks for a `BGContinuedProcessingTask`, which shows its
///   progress in the system UI and lets the person stop it there. If the system won't run
///   one now, the work simply carries on in the foreground.
/// - **Memory:** a slice checks `SlicingSession.estimate()` first and SlicerKit cancels it on
///   critical memory pressure; for a scan, a critical memory-pressure event here cancels
///   the reconstruction so iOS doesn't end the app.
@MainActor
final class SliceActivity {
    /// What the system asked for while slicing.
    enum Interruption { case expired, criticalMemory }

    /// Turned off in tests, where there's no app to background.
    let isEnabled: Bool
    private var task: BGContinuedProcessingTask?
    private var memorySource: (any DispatchSourceMemoryPressure)?
    private var onInterruption: ((Interruption) -> Void)?
    private var fraction = 0.0

    /// What runs: names the background task and the system UI's subtitle.
    enum Kind {
        case slice, scan

        var subtitle: String {
            switch self {
            case .slice: String(localized: "Slicing")
            case .scan: String(localized: "Building the model")
            }
        }
    }

    let kind: Kind

    /// Info.plist allows `<bundle id>.slice.*` and `<bundle id>.scan.*` in
    /// `BGTaskSchedulerPermittedIdentifiers`.
    var identifierPrefix: String { (Bundle.main.bundleIdentifier ?? "forge") + (kind == .slice ? ".slice" : ".scan") }

    init(kind: Kind = .slice, isEnabled: Bool = true) {
        self.kind = kind
        self.isEnabled = isEnabled
    }

    func begin(title: String, onInterruption: @escaping (Interruption) -> Void) {
        end(success: false)
        guard isEnabled else { return }
        self.onInterruption = onInterruption
        fraction = 0
        // SlicerKit watches memory during a slice itself (and cancels with advice); a scan's
        // reconstruction has no such guard.
        if kind == .scan { watchMemory() }
        requestBackgroundTime(title: title)
    }

    func update(fraction: Double, stage: String) {
        self.fraction = fraction
        guard let task else { return }
        task.progress.completedUnitCount = Int64((fraction * 100).rounded())
        task.updateTitle(task.title, subtitle: stage)
    }

    func end(success: Bool) {
        memorySource?.cancel()
        memorySource = nil
        onInterruption = nil
        if let task {
            task.progress.completedUnitCount = success ? 100 : task.progress.completedUnitCount
            task.setTaskCompleted(success: success)
        }
        task = nil
    }

    // MARK: Background time

    private func requestBackgroundTime(title: String) {
        let identifier = "\(identifierPrefix).\(UUID().uuidString)"
        let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { [weak self] task in
            MainActor.assumeIsolated {
                guard let self, let task = task as? BGContinuedProcessingTask else {
                    task.setTaskCompleted(success: false)
                    return
                }
                self.attach(task)
            }
        }
        guard registered else { return }
        let request = BGContinuedProcessingTaskRequest(
            identifier: identifier, title: title, subtitle: kind.subtitle)
        request.strategy = .fail
        Task {
            do {
                try await BGTaskScheduler.shared.submitTaskRequest(request)
            } catch {
                Logger.slicing.info("No background time for this slice: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func attach(_ task: BGContinuedProcessingTask) {
        guard onInterruption != nil else {
            task.setTaskCompleted(success: false)
            return
        }
        self.task = task
        task.progress.totalUnitCount = 100
        task.progress.completedUnitCount = Int64((fraction * 100).rounded())
        task.expirationHandler = { [weak self] in
            Task { @MainActor in self?.interrupt(.expired) }
        }
    }

    // MARK: Memory

    private func watchMemory() {
        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.critical], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.interrupt(.criticalMemory) }
        }
        source.resume()
        memorySource = source
    }

    private func interrupt(_ interruption: Interruption) {
        let handler = onInterruption
        end(success: false)
        handler?(interruption)
    }
}

extension Logger {
    static let slicing = Logger(subsystem: Bundle.main.bundleIdentifier ?? "forge", category: "slicing")
}
