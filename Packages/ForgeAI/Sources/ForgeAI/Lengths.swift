// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Lengths written in inches, feet or centimeters, found and converted by plain parsing
/// rather than by a model (forge D-51: deterministic helpers for numbers and units).
public enum Lengths {
    /// `text` with the millimeters after each length in another unit:
    /// "about 1 inch wide" → "about 1 inch (25.4 mm) wide", "3/4\"" → "3/4\" (19.05 mm)".
    public static func annotatingMillimeters(in text: String) -> String {
        let ns = NSString(string: text)
        var result = ""
        var last = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard let value = number(ns.substring(with: match.range(at: 1))),
                  let factor = factor(ns.substring(with: match.range(at: 2)).lowercased()) else { continue }
            let end = match.range.location + match.range.length
            result += ns.substring(with: NSRange(location: last, length: end - last))
            result += " (\(JSONValue.format((value * factor * 100).rounded() / 100)) mm)"
            last = end
        }
        return result + ns.substring(from: last)
    }

    // A number (decimal, fraction, or whole and fraction), then a unit. A bare "in" counts only
    // before punctuation, the end, or a word that follows a size ("1 in wide").
    private static let regex = try! NSRegularExpression(
        pattern: #"(\d+\s+\d+/\d+|\d+/\d+|\d+(?:\.\d+)?)\s*(inches|inch|in\.|in(?=\s*(?:$|[,.;:)]|wide|long|tall|high|deep|thick|across|diameter|x\b|by\b))|"|″|”|feet|foot|ft\.?|'|′|centimet(?:er|re)s?|cm)"#,
        options: [.caseInsensitive])

    private static func number(_ text: String) -> Double? {
        let parts = text.split(whereSeparator: \.isWhitespace)
        if parts.count == 2, let whole = Double(parts[0]), let fraction = number(String(parts[1])) { return whole + fraction }
        let halves = text.split(separator: "/")
        if halves.count == 2, let n = Double(halves[0]), let d = Double(halves[1]), d != 0 { return n / d }
        return Double(text)
    }

    private static func factor(_ unit: String) -> Double? {
        switch unit {
        case "inches", "inch", "in", "in.", "\"", "″", "”": 25.4
        case "feet", "foot", "ft", "ft.", "'", "′": 304.8
        case let u where u.hasPrefix("centimet") || u == "cm": 10
        default: nil
        }
    }
}
