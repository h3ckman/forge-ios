// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation

/// A printer's look as the Live Activity carries it: the identity color's id and the SF Symbol
/// the person picked or the name suggested. Plain strings, so a hub or relay can send them in
/// a push-to-start's attributes; a color this version doesn't know draws as no color.
public struct PrintActivityLook: Codable, Hashable, Sendable {
    /// An `IdentityColor` raw value, such as "blue".
    public var color: String?
    /// An SF Symbol name, such as "printer.fill".
    public var symbol: String?

    public init(color: String? = nil, symbol: String? = nil) {
        self.color = color
        self.symbol = symbol
    }

    public init(_ touch: PersonalTouch) {
        self.init(color: touch.color.rawValue, symbol: touch.symbol)
    }

    public var identityColor: IdentityColor? { color.flatMap(IdentityColor.init(rawValue:)) }
}
