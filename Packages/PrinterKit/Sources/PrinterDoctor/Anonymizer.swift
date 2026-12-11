// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Strips what identifies a person's network or hardware from log text: IP addresses,
/// host names, serial-device ids, home folders. Used before log excerpts leave the device
/// (forge D-24, D-50) and to prepare test fixtures from real logs.
public struct Anonymizer: Sendable {
    public init() {}

    private static let rules: [(pattern: String, replacement: String)] = [
        // Serial devices: /dev/serial/by-id/usb-Klipper_stm32f103xe_0000-if00
        (#"/dev/serial/by-(?:id|path)/[^\s'"]+"#, "/dev/serial/by-id/<serial>"),
        (#"\b(?:usb|platform|pci)-[0-9A-Za-z_:.\-]{6,}(?:-if\d+(?:-port\d+)?)?\b"#, "<serial>"),
        // Moonraker's machine report: `serial_number: 0123abcd…`
        (#"(serial_number\s*[:=]\s*)\S+"#, "$1<serial>"),
        // Klipper's `canbus_uuid: 0123456789ab`
        (#"(canbus_uuid\s*[:=]\s*)[0-9a-fA-F]{12}"#, "$1<uuid>"),
        // IPv4
        (#"\b(?:25[0-5]|2[0-4]\d|1?\d?\d)(?:\.(?:25[0-5]|2[0-4]\d|1?\d?\d)){3}\b"#, "<ip>"),
        // IPv6 (four or more groups, so clock times like 07:24:30 stay)
        (#"(?<![0-9A-Za-z:])(?:[0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4}(?![0-9A-Za-z:])"#, "<ip>"),
        (#"(?<![0-9A-Za-z:])(?:[0-9a-fA-F]{1,4}:){1,6}:(?:[0-9a-fA-F]{1,4}(?::[0-9a-fA-F]{1,4}){0,5})?(?![0-9A-Za-z:])"#, "<ip>"),
        // Host names: printer.local, Host Name: …, mDNS names
        (#"\b[A-Za-z0-9][A-Za-z0-9\-]*\.(?:local|lan|home|ts\.net|internal)\b"#, "<host>"),
        (#"(Host Name:\s*)\S+"#, "$1<host>"),
        (#"(hostname\s*[:=]\s*)\S+"#, "$1<host>"),
        // Home folders: /home/pi/… → /home/<user>/…
        (#"/home/[^/\s'"]+"#, "/home/<user>"),
        (#"/Users/[^/\s'"]+"#, "/Users/<user>"),
        // E-mail addresses
        (#"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#, "<email>"),
    ]

    private static let compiled: [(NSRegularExpression, String)] = rules.compactMap { rule in
        (try? NSRegularExpression(pattern: rule.pattern)).map { ($0, rule.replacement) }
    }

    /// The text with every rule applied.
    public func anonymize(_ text: String) -> String {
        var result = text
        for (expression, replacement) in Self.compiled {
            let range = NSRange(result.startIndex..., in: result)
            result = expression.stringByReplacingMatches(in: result, range: range, withTemplate: replacement)
        }
        return result
    }

    public func anonymize(_ document: LogDocument) -> LogDocument {
        var copy = document
        copy.lines = document.lines.map(anonymize)
        return copy
    }
}
