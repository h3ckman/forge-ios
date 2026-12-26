// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore

/// Plain words for what stops a saved draft from opening or being saved back: what happened,
/// and what to do next.
enum DraftProblem {
    static func message(for error: any Error) -> String { "" }
}
