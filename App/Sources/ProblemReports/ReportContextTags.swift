// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import PrinterKit

/// The fixed words the app puts in a report's context. Each is a literal here, so nothing a
/// person named or typed can reach a report through them (forge D-60).
enum ReportContextTags {
    static func screen(_ tab: RootView.Section) -> ContextTag {
        switch tab {
        case .discover: ContextTag("discover")
        case .create, .createPlates: ContextTag("create")
        case .projects, .library: ContextTag("library")
        case .printer, .savedPrinter: ContextTag("printer")
        case .search: ContextTag("search")
        }
    }

    static func screen(_ mode: WorkspaceModel.Mode) -> ContextTag {
        switch mode {
        case .prepare: ContextTag("prepare")
        case .preview: ContextTag("preview")
        }
    }

    static let settings = ContextTag("settings")

    /// The connector's kind, never its address or the printer's name.
    static func connector(_ id: ConnectorID?) -> ContextTag? {
        switch id {
        case nil: nil
        case .export?: ContextTag("export")
        case .moonraker?: ContextTag("moonraker")
        case .octoPrint?: ContextTag("octoprint")
        default: ContextTag("other")
        }
    }

    static func ai(_ choice: AIProviderChoice?) -> ContextTag {
        switch choice {
        case nil: ContextTag("ai.none")
        case .automatic?: ContextTag("ai.automatic")
        case .appleOnDevice?: ContextTag("ai.apple")
        case .forgeOnDevice?: ContextTag("ai.forge")
        case .claude?: ContextTag("ai.claude")
        case .off?: ContextTag("ai.off")
        }
    }

    /// The slicer's kind, by its id.
    static func slicer(_ id: String) -> ContextTag {
        switch id {
        case "orcaslicer": ContextTag("slicer.orcaslicer")
        case "prusaslicer": ContextTag("slicer.prusaslicer")
        default: ContextTag("slicer.other")
        }
    }

    /// A slicer whose profiles couldn't be read, by its id.
    static func unreadableSlicer(_ id: String) -> ContextTag {
        switch id {
        case "orcaslicer": ContextTag("slicer.orcaslicer.unreadable")
        case "prusaslicer": ContextTag("slicer.prusaslicer.unreadable")
        default: ContextTag("slicer.other.unreadable")
        }
    }

    /// Why one couldn't be, by kind, never the error's own words: they can hold a path.
    static func unreadable(_ problem: UnreadableSlicer.Problem) -> ContextTag {
        switch problem {
        case .unavailable: ContextTag("unreadable.unavailable")
        case .engine: ContextTag("unreadable.engine")
        case .empty: ContextTag("unreadable.empty")
        case .other: ContextTag("unreadable.other")
        }
    }

    static let tips = ContextTag("tips")
}
