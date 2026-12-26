// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Holds a coordinated write of a project, so a save into it waits until `release()`.
final class HeldProject: Sendable {
    private let released = DispatchSemaphore(value: 0)

    /// Returns once the project is held.
    init(_ project: URL) async {
        let released = released
        await withCheckedContinuation { held in
            Thread.detachNewThread {
                var error: NSError?
                NSFileCoordinator().coordinate(writingItemAt: project, options: .forMerging, error: &error) { _ in
                    held.resume()
                    released.wait()
                }
            }
        }
    }

    func release() { released.signal() }
}
