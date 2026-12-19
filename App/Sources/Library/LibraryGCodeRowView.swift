// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import GCodeKit
import ProjectFormat
import SwiftUI

/// One G-code file of a project in words: "3 h 12 m · 12 g · 0.20 mm", then "Workshop · Sliced
/// 10 Dec · In iCloud", with Print… trailing (under the words at accessibility sizes). What the
/// slicer wrote is read from the file as the row appears; until then the line names the file.
struct LibraryGCodeRowView: View {
    let file: ProjectFile
    let record: ProjectDetails.Print?
    let store: ProjectsStore
    let print: () -> Void
    @State private var metadata: GCodeDocument.Metadata?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        layout {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(headline).monospacedDigit()
                Text(subline).font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Button(action: print) {
                Text("Print…", tableName: "Library", comment: "Project page: prints this G-code file")
            }
            .actionButton(.secondary)
            .accessibilityIdentifier("library.gcode.print")
        }
        .task(id: file.url) { metadata = await store.metadata(for: file) }
    }

    private var headline: String {
        var parts: [String] = []
        if let duration = record?.duration ?? metadata?.estimatedDuration {
            parts.append(duration.formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2)))
        }
        if let grams = record?.grams ?? metadata?.filamentGrams {
            parts.append(grams.formatted(.number.precision(.fractionLength(grams < 10 ? 1 : 0))) + " g")
        }
        if let layer = metadata?.layerHeight {
            parts.append(layer.formatted(.number.precision(.fractionLength(2))) + " mm")
        }
        return parts.isEmpty ? file.name : parts.joined(separator: " · ")
    }

    private var subline: String {
        var parts: [String] = []
        if let printer = record?.printer { parts.append(printer) }
        if let date = record?.created ?? file.modified {
            parts.append(String(localized: "Sliced \(date.formatted(.dateTime.day().month()))", table: "Library",
                                comment: "Project page: when the G-code was sliced"))
        }
        if file.isInCloudOnly { parts.append(String(localized: "In iCloud", table: "Library", comment: "Project page: the file isn't downloaded")) }
        return parts.joined(separator: " · ")
    }
}
