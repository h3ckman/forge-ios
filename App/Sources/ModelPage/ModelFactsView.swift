// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// A model's facts: a `MetricStrip` with a chip per known fact, the fit in words under it, and
/// marks for supports and remixes. At the accessibility sizes, where the strip keeps one row and
/// clips, the facts are rows in a card. A Library file's facts are rows: kind, size, date, place.
struct ModelFactsView: View {
    let subject: ModelPageSubject
    let fit: ModelFit
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Fact: Identifiable {
        let id: String
        let label: String
        let value: String
        var unit: String?
        let systemImage: String
        var tint: Color?
    }

    var body: some View {
        if let facts = subject.fileFacts {
            fileRows(facts)
        } else {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                let facts = catalogFacts
                if !facts.isEmpty {
                    if typeSize.isAccessibilitySize { rows(facts) } else { strip(facts) }
                }
                Label {
                    Text(fit.line)
                } icon: {
                    if let symbol = fit.systemImage { Image(systemName: symbol).foregroundStyle(tint ?? .secondary) }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("model.fit")
                let marks = self.marks
                if !marks.isEmpty { CardMarks(marks) }
            }
        }
    }

    private var tint: Color? {
        switch fit.tone {
        case .positive: Color(Tokens.Color.Status.success)
        case .caution: Color(Tokens.Color.Status.warning)
        case nil: nil
        }
    }

    private var catalogFacts: [Fact] {
        guard let item = subject.item else { return [] }
        var facts: [Fact] = []
        if let value = fit.value, let symbol = fit.systemImage {
            facts.append(Fact(id: "fit", label: String(localized: "Fit", table: "Discover", comment: "Model page: fact label"),
                              value: value, systemImage: symbol, tint: tint))
        }
        if let size = subject.size {
            facts.append(Fact(id: "size", label: String(localized: "Size", table: "Discover", comment: "Model page: fact label"),
                              value: size.formatted, systemImage: "ruler"))
        }
        if let minutes = item.printMinutes {
            let time = Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
            facts.append(Fact(id: "time", label: String(localized: "Print Time", table: "Discover", comment: "Model page: fact label"),
                              value: time, systemImage: "clock"))
        }
        if let grams = item.filamentGrams {
            facts.append(Fact(id: "filament", label: String(localized: "Filament", table: "Discover", comment: "Model page: fact label"),
                              value: grams.formatted(.number.precision(.fractionLength(0))), unit: "g", systemImage: "scalemass"))
        }
        if let material = item.material {
            facts.append(Fact(id: "material", label: String(localized: "Material", table: "Discover", comment: "Model page: fact label"),
                              value: material, systemImage: "circle.circle"))
        }
        if let nozzle = item.nozzle {
            facts.append(Fact(id: "nozzle", label: String(localized: "Nozzle", table: "Discover", comment: "Model page: fact label"),
                              value: nozzle.formatted(.number.precision(.fractionLength(1...2))), unit: "mm", systemImage: "smallcircle.filled.circle"))
        }
        if let parts = item.parts {
            facts.append(Fact(id: "parts", label: String(localized: "Parts", table: "Discover", comment: "Model page: fact label"),
                              value: parts.formatted(), systemImage: "square.on.square"))
        }
        return facts
    }

    private var marks: [CardMark] {
        var marks: [CardMark] = []
        if subject.flags.contains(.presupported) {
            marks.append(CardMark(id: "supports", title: Text("Supports Included", tableName: "Discover", comment: "Model page: a mark"),
                                  systemImage: "checkmark.seal", tone: .positive))
        }
        if subject.flags.contains(.remix) {
            marks.append(CardMark(id: "remix", title: Text("Remix", tableName: "Discover", comment: "Model page: a mark"),
                                  systemImage: "arrow.triangle.branch"))
        }
        return marks
    }

    private func strip(_ facts: [Fact]) -> some View {
        MetricStrip {
            ForEach(facts) { fact in
                MetricChip(Text(fact.label), value: Text(fact.value), unit: fact.unit.map { Text(verbatim: $0) },
                           systemImage: fact.systemImage, tint: fact.tint)
                    .accessibilityIdentifier("model.fact.\(fact.id)")
            }
        }
    }

    private func rows(_ facts: [Fact]) -> some View {
        RowsCard {
            ForEach(facts) { fact in
                LabeledContent {
                    Text(fact.unit.map { "\(fact.value) \($0)" } ?? fact.value)
                } label: {
                    Label {
                        Text(fact.label)
                    } icon: {
                        Image(systemName: fact.systemImage).foregroundStyle(fact.tint ?? .secondary)
                    }
                }
                .accessibilityIdentifier("model.fact.\(fact.id)")
            }
        }
    }

    private func fileRows(_ facts: ModelPageSubject.FileFacts) -> some View {
        RowsCard {
            LabeledContent(String(localized: "Kind", table: "Discover", comment: "Model page, a Library file: row label"), value: facts.kind)
            if let bytes = facts.bytes {
                LabeledContent(String(localized: "Size", table: "Discover", comment: "Model page, a Library file: row label"),
                               value: bytes.formatted(.byteCount(style: .file)))
            }
            if let modified = facts.modified {
                LabeledContent(String(localized: "Modified", table: "Discover", comment: "Model page, a Library file: row label"),
                               value: modified.formatted(date: .abbreviated, time: .shortened))
            }
            if let location = facts.location {
                LabeledContent(String(localized: "Where", table: "Discover", comment: "Model page, a Library file: row label"),
                               value: facts.isInCloudOnly
                                   ? String(localized: "\(location), in iCloud only", table: "Discover",
                                            comment: "Model page, a Library file: its place when it isn't downloaded")
                                   : location)
            }
        }
    }
}
