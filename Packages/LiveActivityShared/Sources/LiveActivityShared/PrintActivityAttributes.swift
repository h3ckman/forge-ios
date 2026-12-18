// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The print Live Activity's attributes. One activity per print; the app starts it, a push
/// may later start or update it (forge D-13, D-24 opt-in). They can't change while the
/// activity runs, so the printer's look and which design draws it are fixed per print.
/// `look` and `usesKitLook` are optional, so attributes pushed without them still decode.
public struct PrintActivityAttributes: Codable, Hashable, Sendable {
    public var info: PrintActivityInfo
    /// The printer's own color and symbol; nil draws the activity in its state colors alone.
    public var look: PrintActivityLook?
    /// True draws the rebuilt activity (the UI overhaul's phase 1); false or missing, today's.
    public var usesKitLook: Bool?

    public init(info: PrintActivityInfo, look: PrintActivityLook? = nil, usesKitLook: Bool? = nil) {
        self.info = info
        self.look = look
        self.usesKitLook = usesKitLook
    }
}

#if os(iOS)
import ActivityKit

extension PrintActivityAttributes: ActivityAttributes {
    public typealias ContentState = PrintActivityState
}
#endif
