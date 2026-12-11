// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import ActivityKit

/// The print Live Activity's attributes. One activity per print; the app starts it, a push
/// may later start or update it (forge D-13, D-24 opt-in).
public struct PrintActivityAttributes: ActivityAttributes, Sendable {
    public typealias ContentState = PrintActivityState

    public var info: PrintActivityInfo

    public init(info: PrintActivityInfo) { self.info = info }
}
#endif
