// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A stable name for "the same problem": the kind, how a crash ended (Mach exception and
/// signal), and the top frames of the blamed thread as binary UUID + offset. Reports with the
/// same signature are the same bug in the same build, so the app groups them and
/// `tools/diagnostics/report_issue.py` files one issue for them.
///
/// Binary UUIDs change with every build, so a signature never spans builds. Once a report is
/// symbolicated, the script groups by function names instead, which do.
public struct ReportSignature: Sendable, Hashable, Codable, CustomStringConvertible {
    /// 16 hex digits.
    public var value: String
    /// The text the hash is made from, kept so the script can check it computes the same one.
    public var basis: String

    /// How many frames count. Five tells different call sites apart without splitting one bug
    /// by the inlining of deeper frames.
    public static let frameCount = 5

    public init(value: String, basis: String) {
        self.value = value
        self.basis = basis
    }

    public init(_ diagnostic: Diagnostic) {
        var parts = [diagnostic.kind.rawValue]
        if diagnostic.kind == .crash {
            parts.append("exc=\(diagnostic.exceptionType.map(String.init) ?? "-")")
            parts.append("sig=\(diagnostic.signal.map(String.init) ?? "-")")
            if let name = diagnostic.exceptionReason?.name { parts.append("objc=\(name)") }
        }
        let frames = diagnostic.topFrames.filter { $0.binaryUUID != nil || $0.binaryName != nil }.prefix(Self.frameCount)
        for frame in frames {
            let binary = frame.binaryUUID?.uuidString.lowercased() ?? frame.binaryName ?? "?"
            let offset = diagnostic.offset(of: frame).map { "0x" + String($0, radix: 16) } ?? "?"
            parts.append("\(binary)+\(offset)")
        }
        basis = parts.joined(separator: "|")
        value = Self.fnv1a64(basis)
    }

    public var description: String { value }

    /// FNV-1a, 64 bits, as 16 lowercase hex digits: the same on every platform and in Python,
    /// unlike `Hasher`, which is seeded per process.
    public static func fnv1a64(_ text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        let hex = String(hash, radix: 16)
        return String(repeating: "0", count: 16 - hex.count) + hex
    }
}

/// Names for the numbers in a crash's metadata.
public enum CrashNames {
    /// `EXC_BAD_ACCESS` and the others, from `<mach/exception_types.h>`.
    public static func exception(_ type: Int?) -> String? {
        guard let type else { return nil }
        return switch type {
        case 1: "EXC_BAD_ACCESS"
        case 2: "EXC_BAD_INSTRUCTION"
        case 3: "EXC_ARITHMETIC"
        case 4: "EXC_EMULATION"
        case 5: "EXC_SOFTWARE"
        case 6: "EXC_BREAKPOINT"
        case 7: "EXC_SYSCALL"
        case 8: "EXC_MACH_SYSCALL"
        case 9: "EXC_RPC_ALERT"
        case 10: "EXC_CRASH"
        case 11: "EXC_RESOURCE"
        case 12: "EXC_GUARD"
        case 13: "EXC_CORPSE_NOTIFY"
        default: "EXC_\(type)"
        }
    }

    /// `SIGSEGV` and the others (Darwin's numbering).
    public static func signal(_ number: Int?) -> String? {
        guard let number else { return nil }
        return switch number {
        case 1: "SIGHUP"
        case 2: "SIGINT"
        case 3: "SIGQUIT"
        case 4: "SIGILL"
        case 5: "SIGTRAP"
        case 6: "SIGABRT"
        case 7: "SIGEMT"
        case 8: "SIGFPE"
        case 9: "SIGKILL"
        case 10: "SIGBUS"
        case 11: "SIGSEGV"
        case 12: "SIGSYS"
        case 13: "SIGPIPE"
        case 14: "SIGALRM"
        case 15: "SIGTERM"
        default: "SIG\(number)"
        }
    }

    /// What a crash most likely was, from its exception, signal and termination reason. Swift's
    /// runtime traps (`fatalError`, a failed `precondition`, force-unwrapping `nil`, an index out
    /// of range, integer overflow) all end as `EXC_BREAKPOINT`/`SIGTRAP` on arm64.
    public static func cause(_ d: Diagnostic) -> CrashCause {
        if d.exceptionReason != nil { return .uncaughtException }
        let reason = d.terminationReason?.lowercased() ?? ""
        if reason.contains("8badf00d") || reason.contains("watchdog") { return .watchdog }
        switch (d.exceptionType, d.signal) {
        case (6, _), (_, 5): return .swiftTrap
        case (1, _), (_, 11), (_, 10): return .badMemoryAccess
        case (_, 6): return .abort
        case (12, _): return .guardViolation
        case (11, _): return .resourceLimit
        default: return .other
        }
    }
}

public enum CrashCause: String, Sendable, Hashable, Codable {
    case swiftTrap, badMemoryAccess, abort, uncaughtException, watchdog, guardViolation, resourceLimit, other
}
