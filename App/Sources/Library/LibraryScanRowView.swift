// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// One scan of a project: its description (or "Scan"), then "3 photos · 2 measurements · 10 Dec".
struct LibraryScanRowView: View {
    let scan: ProjectDetails.Capture

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(scan.description.isEmpty ? String(localized: "Scan", table: "Library", comment: "Project page: a scan with no description")
                                              : scan.description)
                    .lineLimit(2)
                Text(summary).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "camera.viewfinder")
        }
        .accessibilityElement(children: .combine)
    }

    private var summary: String {
        var parts: [String] = []
        parts.append(scan.photos == 1
                     ? String(localized: "1 photo", table: "Library", comment: "Project page: a scan's photo count")
                     : String(localized: "\(scan.photos) photos", table: "Library", comment: "Project page: a scan's photo count"))
        if scan.dimensions > 0 {
            parts.append(scan.dimensions == 1
                         ? String(localized: "1 measurement", table: "Library", comment: "Project page: a scan's measurement count")
                         : String(localized: "\(scan.dimensions) measurements", table: "Library", comment: "Project page: a scan's measurement count"))
        }
        parts.append(scan.created.formatted(.dateTime.day().month()))
        return parts.joined(separator: " · ")
    }
}
