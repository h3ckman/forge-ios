// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Exponential backoff for reconnecting after a dropped connection.
public struct ReconnectPolicy: Sendable, Equatable {
    public var initialDelay: Duration
    public var multiplier: Double
    public var maximumDelay: Duration
    /// `nil` keeps trying forever (the printer may be off for hours).
    public var maximumAttempts: Int?

    public init(
        initialDelay: Duration = .seconds(1),
        multiplier: Double = 2,
        maximumDelay: Duration = .seconds(30),
        maximumAttempts: Int? = nil
    ) {
        self.initialDelay = initialDelay
        self.multiplier = max(1, multiplier)
        self.maximumDelay = maximumDelay
        self.maximumAttempts = maximumAttempts
    }

    /// Never reconnect.
    public static let never = ReconnectPolicy(maximumAttempts: 0)

    /// The wait before attempt `attempt` (1-based): initial × multiplier^(attempt−1),
    /// capped at the maximum.
    public func delay(forAttempt attempt: Int) -> Duration {
        let factor = pow(multiplier, Double(max(0, attempt - 1)))
        let delay = initialDelay * factor
        return min(delay, maximumDelay)
    }
}
