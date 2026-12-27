// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit

/// Sample projects and a simulated printer, for trying Thingforge without a printer or any
/// files: App Review, the store screenshots, and anyone curious (D-36). Off by default.
/// Turned on by the Settings switch, or for UI tests by the launch argument
/// `-demo.enabled YES` (it lands in the defaults' argument domain, so it lasts that launch).
///
/// Nothing here touches the person's own files: the samples live in the app's own
/// Application Support folder, and the simulated printer is one more saved printer that
/// goes away again when demo mode is turned off.
@MainActor @Observable
final class DemoMode {
    static let shared = DemoMode()

    static let enabledKey = "demo.enabled"
    /// The printer that was selected before demo mode, to select again after it.
    static let previousPrinterKey = "demo.previousPrinter"
    /// The simulated printer's record id, the same on every device.
    static let printerID = UUID(uuidString: "7D3E0F00-DE30-4A11-9C0D-000000000001")!

    var isOn: Bool {
        didSet {
            guard isOn != oldValue else { return }
            defaults.set(isOn, forKey: Self.enabledKey)
            apply()
        }
    }

    /// Demo mode came from the launch argument (UI tests and screenshots): no welcome.
    let fromLaunchArgument: Bool

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, arguments: [String] = ProcessInfo.processInfo.arguments) {
        self.defaults = defaults
        isOn = defaults.bool(forKey: Self.enabledKey)
        fromLaunchArgument = arguments.contains("-\(Self.enabledKey)")
    }

    /// The simulated printer as a saved printer.
    static var printerRecord: PrinterRecord {
        PrinterRecord(
            id: printerID,
            name: String(localized: "Workshop"),
            connection: .init(connector: .demo, address: ""),
            machine: MachineDefinition(model: "Ender-3 Pro", buildVolume: BuildVolume(x: 220, y: 220, z: 250), gcodeFlavor: "klipper"),
            hardware: HardwareSnapshot(nozzleDiameter: 0.4, nozzleMaterial: "brass", loadedMaterial: "PLA", buildPlate: "textured PEI")
        )
    }

    /// Brings the printers and the Projects tab in line with `isOn`: at launch, and when the
    /// switch changes. Safe to call again.
    func apply(library: PrinterLibrary = .shared, projects: ProjectsStore = .shared) {
        let demoPrinter = library.records.first { $0.id == Self.printerID }
        if isOn {
            try? DemoContent.write(fresh: fromLaunchArgument)
            try? DemoContent.writeScanSample()
            if library.selected?.id != Self.printerID {
                defaults.set(library.selected?.id.uuidString, forKey: Self.previousPrinterKey)
            }
            if var printer = demoPrinter {
                // One saved by an earlier version has no model, or what its connection calls itself:
                // neither is a printer that the slicer knows.
                if [nil, DemoPrinter.reportedModel].contains(printer.machine.model) {
                    printer.machine.model = Self.printerRecord.machine.model
                    library.save(printer)
                }
            } else {
                library.save(Self.printerRecord)
            }
            library.select(Self.printerID)
        } else if demoPrinter != nil {
            let previous = defaults.string(forKey: Self.previousPrinterKey).flatMap(UUID.init(uuidString:))
            library.remove(Self.printerID)
            if let previous, library.records.contains(where: { $0.id == previous }) { library.select(previous) }
            defaults.removeObject(forKey: Self.previousPrinterKey)
        }
        projects.showSamples(isOn)
    }
}

extension ConnectorID {
    /// The simulated printer of demo mode.
    static let demo = ConnectorID("demo")
}
