// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The print Live Activity's attributes. One activity per print; the app starts it, a push
/// may later start or update it (forge D-13, D-24 opt-in). They can't change while the
/// activity runs, so the printer's look is fixed per print. `look` is optional, so attributes
/// pushed without it still decode, and so do attributes that still carry the `usesKitLook` the
/// UI overhaul's switch once set: the decoder ignores it.
public struct PrintActivityAttributes: Codable, Hashable, Sendable {
    public var info: PrintActivityInfo
    /// The printer's own color and symbol; nil draws the activity in its state colors alone.
    public var look: PrintActivityLook?

    public init(info: PrintActivityInfo, look: PrintActivityLook? = nil) {
        self.info = info
        self.look = look
    }
}

#if os(iOS)
import ActivityKit

extension PrintActivityAttributes: ActivityAttributes {
    public typealias ContentState = PrintActivityState
}
#endif
