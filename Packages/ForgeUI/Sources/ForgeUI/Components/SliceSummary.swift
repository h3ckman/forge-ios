// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What a slice produced: print time, filament, layers, the slicer and version that made
/// it, and its warnings. Every result says which slicer made it (forge docs/ui-design.md).
/// The figures sit in a row and stack when the row doesn't fit. Spec: forge `design/components/slice-summary.md`.
public struct SliceSummary: View {
    /// A slice's figures, as the slicing engine reports them.
    public struct Values: Hashable, Sendable {
        public var printTime: Duration
        public var filamentGrams: Double?
        public var filamentMeters: Double?
        public var layers: Int?
        /// The slicer's name, "OrcaSlicer".
        public var slicer: String
        /// The slicer's version, "2.5.3".
        public var slicerVersion: String
        /// The engine's warnings, already in the user's language.
        public var warnings: [String]

        public init(printTime: Duration, filamentGrams: Double? = nil, filamentMeters: Double? = nil, layers: Int? = nil,
                    slicer: String, slicerVersion: String, warnings: [String] = []) {
            self.printTime = printTime
            self.filamentGrams = filamentGrams
            self.filamentMeters = filamentMeters
            self.layers = layers
            self.slicer = slicer
            self.slicerVersion = slicerVersion
            self.warnings = warnings
        }
    }

    private let values: Values

    public init(_ values: Values) { self.values = values }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Tokens.Spacing.xl) { figures }
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) { figures }
            }
            Text(verbatim: Self.slicerLine(values))
                .font(.forge(Tokens.Typography.caption))
                .foregroundStyle(Tokens.Color.Text.secondary)
            ForEach(values.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.forge(Tokens.Typography.callout))
                    .foregroundStyle(Tokens.Color.Status.warning)
            }
        }
    }

    @ViewBuilder private var figures: some View {
        Figure(value: Self.time(values.printTime),
               spoken: Self.time(values.printTime, width: .wide),
               label: String(localized: "Print time", bundle: .module, comment: "Slice summary: estimated print time"))
        if let filament = Self.filament(values) {
            Figure(value: filament, spoken: filament,
                   label: String(localized: "Filament", bundle: .module, comment: "Slice summary: filament used"))
        }
        if let layers = values.layers {
            Figure(value: layers.formatted(), spoken: layers.formatted(),
                   label: String(localized: "Layers", bundle: .module, comment: "Slice summary: layer count"))
        }
    }

    private struct Figure: View {
        var value: String
        var spoken: String
        var label: String

        var body: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(verbatim: value).font(.forge(Tokens.Typography.numeric))
                Text(verbatim: label).font(.forge(Tokens.Typography.caption)).foregroundStyle(Tokens.Color.Text.secondary)
            }
            .fixedSize()
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityValue(Text(verbatim: spoken))
        }
    }

    // MARK: Formatting

    /// "1 hr, 52 min"; seconds only under a minute.
    nonisolated static func time(_ duration: Duration, width: Duration.UnitsFormatStyle.UnitWidth = .abbreviated,
                     locale: Locale = .autoupdatingCurrent) -> String {
        let units: Set<Duration.UnitsFormatStyle.Unit> = duration < .seconds(60) ? [.seconds] : [.hours, .minutes]
        return duration.formatted(.units(allowed: units, width: width).locale(locale))
    }

    /// Grams when the slicer knows the filament's density, meters otherwise.
    nonisolated static func filament(_ values: Values, locale: Locale = .autoupdatingCurrent) -> String? {
        if let grams = values.filamentGrams {
            return Measurement(value: grams, unit: UnitMass.grams)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                        numberFormatStyle: .number.precision(.fractionLength(grams < 10 ? 1 : 0)))
                    .locale(locale))
        }
        if let meters = values.filamentMeters {
            return Measurement(value: meters, unit: UnitLength.meters)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                        numberFormatStyle: .number.precision(.fractionLength(2)))
                    .locale(locale))
        }
        return nil
    }

    /// "OrcaSlicer 2.5.3": names and versions, not translated.
    nonisolated static func slicerLine(_ values: Values) -> String { "\(values.slicer) \(values.slicerVersion)" }
}

#if DEBUG
private struct SliceSummaryGallery: View {
    var body: some View {
        PreviewGallery {
            PreviewCell(title: "Typical") {
                SliceSummary(.init(printTime: .seconds(6_720), filamentGrams: 18.4, filamentMeters: 6.1, layers: 184,
                                   slicer: "OrcaSlicer", slicerVersion: "2.5.3"))
            }
            PreviewCell(title: "Warnings, meters only") {
                SliceSummary(.init(printTime: .seconds(49_380), filamentMeters: 41.27, layers: 1_212,
                                   slicer: "OrcaSlicer", slicerVersion: "2.5.3",
                                   warnings: ["Floating regions on layer 12", "The model touches the bed edge"]))
            }
            PreviewCell(title: "Short") {
                SliceSummary(.init(printTime: .seconds(42), filamentGrams: 0.4, slicer: "Native (Beta)", slicerVersion: "0.1"))
            }
        }
    }
}

#Preview("Compact", traits: .fixedLayout(width: 393, height: 852)) { SliceSummaryGallery() }
#Preview("Compact height", traits: .fixedLayout(width: 852, height: 393)) { SliceSummaryGallery() }
#Preview("Medium", traits: .fixedLayout(width: 744, height: 1133)) { SliceSummaryGallery() }
#Preview("Expanded", traits: .fixedLayout(width: 1180, height: 820)) { SliceSummaryGallery() }
#Preview("Large", traits: .fixedLayout(width: 1366, height: 1024)) { SliceSummaryGallery() }
#Preview("Large text", traits: .fixedLayout(width: 393, height: 852)) {
    SliceSummaryGallery().environment(\.dynamicTypeSize, .accessibility3)
}
#endif
