// SPDX-License-Identifier: AGPL-3.0-only
import Darwin
import Foundation
import os

/// The memory a Quick Look extension has and uses, logged at each request so the extensions'
/// triangle targets can be set from measurements (forge `docs/plans/3d-memory.md`, question 2;
/// https://github.com/h3ckman/forge/issues/329). In Console: the extension's bundle id as the
/// subsystem, category `memory`. Several thumbnail requests can run at once in one process, and
/// the peak is the process's own since it started, so a request's lines carry an id.
///
/// The probes are written here rather than taken from ForgeLocalModel's `MemoryBudget`, which
/// would link the language model's runtime into both extensions.
struct QuickLookMemory {
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "forge", category: "memory")

    /// Tells one request's lines apart from another's.
    let request: UInt16

    /// Logs the start of a request: the memory left to this process and its footprint.
    /// `kind` says what's asked ("thumbnail", "preview") and `file` is logged only by type.
    init(_ kind: String, file: URL) {
        let request = UInt16.random(in: .min ... .max)
        self.request = request
        let fileType = file.pathExtension.lowercased()
        let bytes = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        Self.log.notice("""
            \(kind, privacy: .public) \(request, privacy: .public) start: .\(fileType, privacy: .public) \
            \(Self.megabytes(Int64(bytes)), privacy: .public) MB file, \
            available \(Self.megabytes(Int64(os_proc_available_memory())), privacy: .public) MB, \
            footprint \(Self.megabytes(Self.footprint().now), privacy: .public) MB
            """)
    }

    /// Logs the end of a request: its outcome, and the footprint now and at its peak.
    func end(_ outcome: String) {
        let footprint = Self.footprint()
        Self.log.notice("""
            request \(request, privacy: .public) end: \(outcome, privacy: .public), \
            footprint \(Self.megabytes(footprint.now), privacy: .public) MB, \
            peak \(Self.megabytes(footprint.peak), privacy: .public) MB
            """)
    }

    /// What a model's read came to, for `end(_:)`.
    static func outcome(fileTriangles: Int, drawnTriangles: Int) -> String {
        fileTriangles == drawnTriangles ? "\(fileTriangles) triangles"
            : "\(fileTriangles) triangles reduced to \(drawnTriangles)"
    }

    /// What failed, by its type only: an error's description can name the file.
    static func outcome(_ error: any Error) -> String {
        "failed: \(String(reflecting: type(of: error)))"
    }

    /// The process's footprint as jetsam counts it (`phys_footprint`), now and at its peak.
    private static func footprint() -> (now: Int64, peak: Int64) {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (-1, -1) }
        return (Int64(info.phys_footprint), Int64(info.ledger_phys_footprint_peak))
    }

    private static func megabytes(_ bytes: Int64) -> String {
        bytes < 0 ? "unknown" : String(format: "%.1f", Double(bytes) / 1_048_576)
    }
}
