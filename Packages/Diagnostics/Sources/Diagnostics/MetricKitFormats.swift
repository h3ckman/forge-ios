// SPDX-License-Identifier: MPL-2.0
import Foundation

/// MetricKit's JSON writes measurements as formatted text ("20 secs.", "1.40 sec",
/// "2,000 byte", "200,000 kB", "1000 ms per s") and dates in two layouts. These read them
/// back into numbers in base units: seconds and bytes.
public enum MetricKitFormats {
    /// Seconds from a duration such as "4.2 sec", "20 secs.", "350 ms", "2 min" or "1 hr".
    public static func seconds(_ text: String?) -> Double? {
        guard let (value, unit) = measurement(text) else { return nil }
        switch unit {
        case "", "s", "sec", "secs", "second", "seconds": return value
        case "ms", "msec", "millisecond", "milliseconds": return value / 1_000
        case "µs", "us", "microsecond", "microseconds": return value / 1_000_000
        case "ns", "nanosecond", "nanoseconds": return value / 1_000_000_000
        case "min", "mins", "minute", "minutes": return value * 60
        case "h", "hr", "hrs", "hour", "hours": return value * 3_600
        default: return nil
        }
    }

    /// Bytes from a size such as "2,000 byte", "200,000 kB", "12 MB" or "1.5 GB" (decimal
    /// units, as `Measurement<UnitInformationStorage>` writes them; "KiB" and friends binary).
    public static func bytes(_ text: String?) -> Double? {
        guard let (value, unit) = measurement(text) else { return nil }
        let scale: Double? = switch unit.lowercased() {
        case "", "b", "byte", "bytes": 1
        case "kb", "kilobyte", "kilobytes": 1e3
        case "mb", "megabyte", "megabytes": 1e6
        case "gb", "gigabyte", "gigabytes": 1e9
        case "tb", "terabyte", "terabytes": 1e12
        case "kib": 1_024
        case "mib": 1_048_576
        case "gib": 1_073_741_824
        default: nil
        }
        return scale.map { value * $0 }
    }

    /// A plain count, such as "100 kiloinstructions" → 100 000, or "30".
    public static func count(_ text: String?) -> Double? {
        guard let (value, unit) = measurement(text) else { return nil }
        if unit.lowercased().hasPrefix("kilo") { return value * 1e3 }
        if unit.lowercased().hasPrefix("mega") { return value * 1e6 }
        if unit.lowercased().hasPrefix("giga") { return value * 1e9 }
        return value
    }

    /// The leading number of a formatted measurement and its unit, lowercased only where case
    /// carries no meaning. "1,000" is a thousand and "1,5" one and a half: a comma followed by
    /// exactly three digits groups thousands, any other comma is a decimal point.
    static func measurement(_ text: String?) -> (Double, String)? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        var number = ""
        var rest = Substring(text)
        let chars = Array(text)
        var i = 0
        if i < chars.count, chars[i] == "-" || chars[i] == "+" { number.append(chars[i]); i += 1 }
        while i < chars.count {
            let c = chars[i]
            if c.isASCII, c.isNumber { number.append(c); i += 1; continue }
            if c == "." { number.append("."); i += 1; continue }
            if c == "," || c == "\u{202F}" || c == "\u{00A0}" || c == "'" {
                var digits = 0
                var j = i + 1
                while j < chars.count, chars[j].isASCII, chars[j].isNumber { digits += 1; j += 1 }
                if digits == 3 { i += 1; continue }
                if c == "," && digits > 0 { number.append("."); i += 1; continue }
                break
            }
            break
        }
        guard let value = Double(number) else { return nil }
        rest = Substring(chars[i...])
        var unit = rest.trimmingCharacters(in: .whitespaces)
        if let space = unit.firstIndex(of: " ") { unit = String(unit[..<space]) }
        while unit.hasSuffix(".") { unit.removeLast() }
        let lower = unit.lowercased()
        // Sizes keep their case ("MB" vs "mb" don't differ, but "Mb" would); time units don't.
        return (value, ["kb", "mb", "gb", "tb", "kib", "mib", "gib", "b"].contains(lower) ? unit : lower)
    }

    /// A payload date: "2020-10-10 19:35:24 +0000" (iOS), or without the zone in the device's
    /// local time (macOS 12's simulated payloads), or ISO 8601.
    public static func date(_ text: String?) -> Date? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        // Made per call: dates are read a few times per payload, and a shared DateFormatter
        // isn't Sendable.
        for layout in ["yyyy-MM-dd HH:mm:ss Z", "yyyy-MM-dd HH:mm:ss"] {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = layout
            if let d = f.date(from: text) { return d }
        }
        return try? Date(text, strategy: .iso8601)
    }
}
