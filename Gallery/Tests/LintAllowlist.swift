// SPDX-License-Identifier: AGPL-3.0-only

/// The deliberate exceptions to the source lint and to rule 49's registry check, each with its
/// reason. "Fix pending" marks one left for a later session to fix. An entry that no longer
/// matches anything fails the lint, so the list only shrinks.
enum LintAllowlist {
    struct Exception {
        let path: String
        let pattern: String
        let reason: String
    }

    private static let chartMarks = "Swift Charts' ChartContent.cornerRadius on its marks, the current API, not the view modifier."

    static let exceptions: [Exception] = [
        // Old spellings (SWIFTUI-17)
        Exception(path: "Packages/ForgeUI/Sources/ForgeUI/Patterns/RowsAndStatus/Metrics.swift", pattern: ".cornerRadius(",
                  reason: chartMarks),
        Exception(path: "Gallery/Sources/Entries/Native/ChartComposites.swift", pattern: ".cornerRadius(", reason: chartMarks),
        Exception(path: "Gallery/Sources/Entries/Native/StatusAndData.swift", pattern: ".cornerRadius(", reason: chartMarks),

        // Literal colors (UI-31): painted art and sample data, not interface color
        Exception(path: "Packages/ForgeUI/Sources/ForgeUI/Kit/Backdrop.swift", pattern: "color components",
                  reason: "The painted sky and night backdrops glass is reviewed over (rule 33)."),
        Exception(path: "Packages/ForgeUI/Sources/ForgeUI/Patterns/Capture/CaptureScene.swift", pattern: "color components",
                  reason: "The painted stand-in for a camera feed, which stays neutral (rule 48)."),
        Exception(path: "Packages/ForgeUI/Sources/ForgeUI/Patterns/GlassAndMedia/BuildPlate.swift", pattern: "color components",
                  reason: "The painted build plate's metal."),
        Exception(path: "Gallery/Sources/Entries/Patterns/Collections/CollectionSamples.swift", pattern: "color components",
                  reason: "Painted sample thumbnails of a printer's enclosure."),
        Exception(path: "Gallery/Sources/Entries/Native/Effects.swift", pattern: "color components",
                  reason: "The drawn hotend nozzle's steel and brass."),
        Exception(path: "Gallery/Sources/Entries/Native/Glass/MediaScanPlaceholder.swift", pattern: "color components",
                  reason: "The sheet of paper in the drawn scan."),
        Exception(path: "Gallery/Sources/Entries/Native/Glance/StandBy.swift", pattern: "color components",
                  reason: "StandBy's night mode red, as iOS draws it."),
        Exception(path: "Gallery/Sources/SampleData/Samples.swift", pattern: "color components",
                  reason: "Sample filaments' own colors (rule 32)."),
        Exception(path: "Gallery/Sources/Settings/IconTemplates.swift", pattern: "color components",
                  reason: "App icon designs: art, not interface color."),

        // The main queue (SWIFT-6)
        Exception(path: "Gallery/Sources/Shell/GalleryPerformance.swift", pattern: "DispatchQueue.main",
                  reason: "Runs after the run-loop turn, once the first frame commits, which Swift concurrency has no way to wait for."),
    ]

    static func reason(for path: String, pattern: String) -> String? {
        exceptions.first { $0.path == path && $0.pattern == pattern }?.reason
    }

    /// Public ForgeUI styles without a Gallery entry yet (rule 49), by type name.
    static let stylesPendingAnEntry: [String: String] = [:]
}
