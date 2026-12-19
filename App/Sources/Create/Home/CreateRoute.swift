// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The pages Create's stack pushes from its home.
enum CreateRoute: Hashable {
    /// The typing page: the draft's description, what it's made as and its dimensions.
    case typing
    /// Every kept plate.
    case plates
}
