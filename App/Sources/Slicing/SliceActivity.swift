// SPDX-License-Identifier: AGPL-3.0-only
import BackgroundTasks
import Foundation
import os

/// Keeps a long slice (or a scan's reconstruction, `Kind.scan`) going when the person leaves
/// the app, and watches memory while it runs (forge-ios CLAUDE.md "Slicing", SlicerKit
/// docs/on-device.md).
///
/// - **Background:** each slice asks for a `BGContinuedProcessingTask`, which shows its
///   progress in the system UI and lets the person stop it there. If the system won't run
///   one now, the slice simply carries on in the foreground.
/// - **Memory:** before slicing, a plate that clearly won't fit in the memory left gets
///   advice instead of a crash; while slicing, a critical memory-pressure event cancels the
///   slice so iOS doesn't end the app.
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
        watchMemory()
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

    /// Whether a plate this size is likely to slice in the memory the app has left. A rough
    /// guide (SlicerKit 0.0.1 has no `estimate()`): the engine's base use plus a budget per
    /// triangle, against `os_proc_available_memory()`. Nil means there's no limit to check
    /// (the simulator, macOS).
    static func memoryAdvice(triangles: Int, available: Int = os_proc_available_memory()) -> SliceFailure? {
        guard available > 0 else { return nil }
        let needed = 200 << 20 + triangles * 2_000
        return needed > available ? .lowMemory : nil
    }
}

extension Logger {
    static let slicing = Logger(subsystem: Bundle.main.bundleIdentifier ?? "forge", category: "slicing")
}
