// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum SizeText {
    /// "42.0 × 30.5 × 12.0 mm": width (X) × depth (Y) × height (Z).
    public static func millimetres(_ size: SIMD3<Double>) -> String {
        let f = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1))
        return String(localized: "\(size.x.formatted(f)) × \(size.y.formatted(f)) × \(size.z.formatted(f)) mm", bundle: .module)
    }
}
