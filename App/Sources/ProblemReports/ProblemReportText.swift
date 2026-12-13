// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import Foundation

/// The words for problem reports, from the String Catalog. The package gives the facts
/// (`ReportSummary`); these say them to the person.
enum ProblemReportText {
    /// "Thingforge stopped responding for 4.2 s on Prepare".
    static func title(_ s: ReportSummary) -> String {
        let screen = s.screen.map(screenName)
        let seconds = s.duration.map(duration)
        switch s.kind {
        case .crash:
            if let screen { return String(localized: "Thingforge quit unexpectedly on \(screen)") }
            return String(localized: "Thingforge quit unexpectedly")
        case .hang:
            switch (seconds, screen) {
            case let (seconds?, screen?): return String(localized: "Thingforge stopped responding for \(seconds) on \(screen)")
            case let (seconds?, nil): return String(localized: "Thingforge stopped responding for \(seconds)")
            case let (nil, screen?): return String(localized: "Thingforge stopped responding on \(screen)")
            case (nil, nil): return String(localized: "Thingforge stopped responding")
            }
        case .appLaunch:
            if let seconds { return String(localized: "Thingforge took \(seconds) to open") }
            return String(localized: "Thingforge was slow to open")
        case .cpuException:
            if let screen { return String(localized: "Thingforge kept the processor busy on \(screen)") }
            return String(localized: "Thingforge kept the processor busy")
        case .diskWriteException:
            return String(localized: "Thingforge wrote a lot to storage")
        }
    }

    static func kind(_ kind: DiagnosticKind) -> String {
        switch kind {
        case .crash: String(localized: "Quit unexpectedly")
        case .hang: String(localized: "Stopped responding")
        case .appLaunch: String(localized: "Slow to open")
        case .cpuException: String(localized: "Processor use")
        case .diskWriteException: String(localized: "Storage writes")
        }
    }

    static func symbol(_ kind: DiagnosticKind) -> String {
        switch kind {
        case .crash: "exclamationmark.octagon"
        case .hang: "hourglass"
        case .appLaunch: "timer"
        case .cpuException: "cpu"
        case .diskWriteException: "internaldrive"
        }
    }

    /// What most likely happened, in plain words.
    static func cause(_ cause: CrashCause) -> String {
        switch cause {
        case .swiftTrap: String(localized: "A safety check in Thingforge's code stopped the app.")
        case .badMemoryAccess: String(localized: "The app read memory it shouldn't have.")
        case .abort: String(localized: "The app stopped itself after an error.")
        case .uncaughtException: String(localized: "A system component reported an error the app didn't handle.")
        case .watchdog: String(localized: "iOS closed the app because it didn't respond in time.")
        case .guardViolation: String(localized: "The app misused a protected system resource.")
        case .resourceLimit: String(localized: "The app went over a system limit.")
        case .other: String(localized: "The report doesn't say more.")
        }
    }

    static func screenName(_ tag: ContextTag) -> String {
        switch tag.rawValue {
        case "discover": String(localized: "Discover")
        case "create": String(localized: "Create")
        // Reports from earlier versions say "projects".
        case "library", "projects": String(localized: "Library")
        case "printer": String(localized: "Printer")
        case "search": String(localized: "Search")
        case "prepare": String(localized: "Prepare")
        case "preview": String(localized: "Preview")
        case "settings": String(localized: "Settings")
        default: tag.rawValue
        }
    }

    static func connectorName(_ tag: ContextTag) -> String {
        switch tag.rawValue {
        case "export": String(localized: "Export only")
        case "moonraker": "Moonraker"
        case "octoprint": "OctoPrint"
        default: String(localized: "Other")
        }
    }

    /// Our signpost intervals' names (forge `spec/trace-names.md`).
    static func intervalName(_ name: String) -> String {
        switch name {
        case "launch.setup": String(localized: "Getting ready at launch")
        case "slice.run": String(localized: "Slicing")
        case "profiles.load": String(localized: "Loading slicer profiles")
        case "printer.connect": String(localized: "Connecting to the printer")
        case "catalogue.home": String(localized: "Loading Discover")
        default: name
        }
    }

    static func duration(_ seconds: Double) -> String {
        Measurement(value: seconds, unit: UnitDuration.seconds)
            .formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(seconds < 10 ? 1 : 0))))
    }

    static func bytes(_ bytes: Double) -> String {
        Int64(bytes).formatted(.byteCount(style: .memory))
    }
}
