// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SwiftUI

/// A file on the printer, as Files lists one: its name, and when it changed and its size.
struct PrinterFileRowView: View {
    let file: RemoteFile

    var body: some View {
        Label {
            Text(file.name)
            if let detail = Self.detail(file) {
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "doc.text")
        }
        .accessibilityElement(children: .combine)
    }

    /// "2 days ago · 1.2 MB".
    static func detail(_ file: RemoteFile) -> String? {
        let parts = [file.modified.map { $0.formatted(.relative(presentation: .named)) },
                     file.size.map { Int64($0).formatted(.byteCount(style: .file)) }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
