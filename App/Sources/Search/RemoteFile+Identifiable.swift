// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import Foundation

extension RemoteFile: @retroactive Identifiable {
    public var id: String { (location ?? "") + "/" + path }
    /// The file's name without its folder.
    var name: String { (path as NSString).lastPathComponent }
}
