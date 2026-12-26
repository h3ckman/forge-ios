// SPDX-License-Identifier: AGPL-3.0-only
#if canImport(Sampo3DRender)
import Darwin
import OSLog
import Sampo3DRender
import os

/// How much memory iOS lets this process use, as it says now.
enum ProcessMemory {
    enum Reading: Equatable {
        /// What's left before iOS ends the process, and what it uses (`phys_footprint`), in bytes.
        case measured(available: UInt64, footprint: UInt64)
        /// The Mac and the Simulator have no such limit.
        case unavailable
        /// The footprint couldn't be read; `task_info`'s status.
        case failed(status: Int32)
    }

    static func read() -> Reading {
        #if os(iOS) && !targetEnvironment(simulator) && !targetEnvironment(macCatalyst)
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { return .failed(status: status) }
        return .measured(available: UInt64(os_proc_available_memory()), footprint: info.phys_footprint)
        #else
        return .unavailable
        #endif
    }
}

/// Keeps the renderer's GPU memory within what iOS lets the app use: Metal's own figure is above
/// it on an iPhone, so without this iOS ends the app before the renderer refuses anything
/// (Sampo3D's "The GPU memory budget").
public enum RendererMemoryLimit {
    enum Outcome: Equatable {
        case limited(bytes: UInt64)
        /// There's no figure to pass, so the renderer keeps Metal's.
        case unlimited
        case failed(String)
    }

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "forge", category: "memory")

    /// Call once at launch, before anything draws in 3D. A failure is logged, and 3D then draws
    /// within Metal's figure.
    public static func applyAtLaunch() {
        switch apply(ProcessMemory.read(), configure: RenderContext.configureShared) {
        case .limited(let bytes): log.notice("Renderer memory limit: \(bytes, privacy: .public) bytes")
        case .unlimited: log.notice("Renderer memory limit: none, iOS gave no figure")
        case .failed(let reason): log.error("Renderer memory limit not set: \(reason, privacy: .public)")
        }
    }

    static func apply(_ reading: ProcessMemory.Reading, configure: (ProcessMemoryLimit?) throws -> Void) -> Outcome {
        switch reading {
        case .unavailable: return .unlimited
        case .failed(let status): return .failed("task_info returned \(status)")
        case .measured(let available, let footprint):
            guard available > 0, let limit = ProcessMemoryLimit(bytes: available + footprint) else { return .unlimited }
            do {
                try configure(limit)
                return .limited(bytes: limit.bytes)
            } catch {
                return .failed(String(describing: error))
            }
        }
    }
}
#endif
