// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(Darwin)
import Darwin
#endif
#if os(iOS) || os(visionOS)
import os
#endif

/// Whether the model fits in memory now (forge D-26: iOS 27 still runs on 3–4 GB iPhones).
/// The check reads what the system will still let this app allocate before it's stopped
/// (`os_proc_available_memory`), not the device's total memory, so it accounts for what
/// the rest of the app holds (a sliced plate, a scan).
public struct MemoryBudget: Sendable {
    /// Bytes the app may still allocate; `nil` where the platform doesn't say (macOS).
    public var available: @Sendable () -> Int64?
    /// The device's physical memory.
    public var physical: Int64
    /// Kept free on top of the model's footprint for the rest of the app.
    public var headroom: Int64

    public init(available: @escaping @Sendable () -> Int64? = MemoryBudget.systemAvailable,
                physical: Int64 = Int64(ProcessInfo.processInfo.physicalMemory),
                headroom: Int64 = 300 << 20) {
        self.available = available
        self.physical = physical
        self.headroom = headroom
    }

    /// Devices with less memory than this can't run the model even with the app idle: they
    /// get a plain explanation instead of a download button. 4 GB iPhones (which report a
    /// little under 4 GB) qualify; 3 GB ones don't.
    public static func minimumPhysical(for model: LocalModel) -> Int64 { max(model.minimumPhysicalMemory, model.footprintBytes * 2) }

    public enum Verdict: Sendable, Equatable {
        case fits
        /// Not now: close something (a big plate, a scan) and try again.
        case notNow(neededBytes: Int64, availableBytes: Int64)
        /// Never on this device.
        case deviceTooSmall
    }

    public func verdict(for model: LocalModel) -> Verdict {
        if physical < Self.minimumPhysical(for: model) { return .deviceTooSmall }
        guard let available = available() else { return .fits }
        let needed = model.footprintBytes + headroom
        return available >= needed ? .fits : .notNow(neededBytes: needed, availableBytes: available)
    }

    @Sendable public static func systemAvailable() -> Int64? {
        #if os(iOS) || os(visionOS)
        Int64(os_proc_available_memory())
        #else
        nil
        #endif
    }

    /// The most resident memory this process has had, mapped model weights included (the
    /// footprint leaves out clean file-backed pages): the RAM figure in eval reports.
    public static func peakResident() -> Int64 {
        #if canImport(Darwin)
        var info = mach_task_basic_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Int64(info.resident_size_max) : 0
        #else
        0
        #endif
    }

    /// This process's memory footprint as the system counts it (what jetsam limits on iOS):
    /// for eval reports and logs.
    public static func footprint() -> Int64 {
        #if canImport(Darwin)
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Int64(info.phys_footprint) : 0
        #else
        0
        #endif
    }
}
