// SPDX-License-Identifier: AGPL-3.0-only
import PrinterKit
import SlicerKit

/// A plate's choices with one slicer, for moving them to another's profiles by SlicerKit's rules.
struct SlicerCarry: Sendable {
    /// With the old slicer's printer, process and filament still in it.
    private let configuration: SlicingSession.Configuration

    init(_ picks: ProfilePicks, settings: CommonSettings, profiles: SlicerProfiles) {
        var configuration = SlicingSession.Configuration()
        configuration.printer = picks.printer.flatMap(profiles.profile)
        configuration.process = profiles.library.processes.first { $0.id == picks.process }
        configuration.filament = profiles.library.filaments.first { $0.id == picks.filament }
        configuration.common = EngineSlicer.common(settings)
        self.configuration = configuration
    }

    struct Carried: Sendable, Equatable {
        var picks: ProfilePicks
        var replacements: [SlicerChange.Replacement] = []
        var droppedSettings: [String] = []
    }

    /// The choices with `profiles`: for its printer `chosen`, else for the one like the old printer.
    /// - Returns: Nil when no printer of `profiles` fits or several do, so the person has to choose.
    func carried(to profiles: SlicerProfiles, for chosen: String? = nil, material: String?) -> Carried? {
        // Without an old printer there's nothing to find the new one by.
        guard configuration.printer != nil || chosen != nil else { return nil }
        guard let printer = chosen.flatMap(profiles.profile) ?? configuration.printer.flatMap({ profiles.library.matchingPrinter(for: $0) }) else { return nil }
        var asked = configuration
        var missing: [SlicerChange.Replacement] = []
        while true {
            do {
                let (new, report) = try asked.carried(to: profiles.library, for: printer)
                // What has no counterpart starts as a new plate does, when the slicer says how.
                let picks = profiles.completed(ProfilePicks(printer: printer.id, process: new.process?.id, filament: new.filament?.id), material: material)
                return Carried(picks: picks, replacements: Self.replacements(report) + missing.map { lost in
                    var lost = lost
                    lost.to = lost.kind == .process ? profiles.library.processes.first { $0.id == picks.process }?.name
                        : profiles.library.filaments.first { $0.id == picks.filament }?.name
                    return lost
                }, droppedSettings: report.droppedOverrides.keys.map(\.rawValue).sorted())
            } catch .notFound(kind: .process, _) where asked.process != nil {
                // Left open, and the rest carried.
                missing.append(.init(kind: .process, from: asked.process?.name ?? ""))
                asked.process = nil
            } catch .notFound(kind: .filament, _) where asked.filament != nil {
                missing.append(.init(kind: .filament, from: asked.filament?.name ?? ""))
                asked.filament = nil
            } catch {
                return nil
            }
        }
    }

    private static func replacements(_ report: SlicingSession.Configuration.CarryReport) -> [SlicerChange.Replacement] {
        report.substitutions.map { change in
            let kind: SlicerChange.Replacement.Kind = switch change.kind {
            case .printer: .printer
            case .process: .process
            case .filament: .filament
            }
            return .init(kind: kind, from: change.from, to: change.to)
        }
    }
}
