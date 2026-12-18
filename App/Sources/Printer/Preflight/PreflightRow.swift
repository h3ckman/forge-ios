// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// One preflight check as its row shows it: what kind of row, its symbol, and its words. Every
/// state has its own symbol and words as well as its color (UI-42), so the mapping lives here,
/// apart from the view, where tests can read it.
struct PreflightRow: Identifiable, Equatable {
    enum Kind: Equatable {
        /// Checked and fine.
        case passed
        /// Checked and wrong: the print can't start.
        case failed
        /// Doubtful: the person ticks it to start anyway.
        case warning
        /// Only the person can check it, and ticks it once they have.
        case confirm
    }

    let id: PreflightCheck.ID
    let kind: Kind
    let title: String
    let detail: String?

    /// - Parameters:
    ///   - heaterName: a heater's name in words, for a check that names heaters.
    ///   - hasCamera: the printer has a camera whose still shows under the bed check.
    ///   - fileMaterial: the material the file is for, where it's known.
    ///   - loadedMaterial: the material recorded as loaded on the printer.
    init(_ check: PreflightCheck, heaterName: (Heater.ID) -> String, hasCamera: Bool,
         fileMaterial: String?, loadedMaterial: String?) {
        id = check.id
        switch check.outcome {
        case .passed:
            kind = .passed
            title = Self.title(check.id)
            detail = nil
        case .failed(let issue):
            kind = .failed
            title = Self.title(check.id)
            detail = Self.detail(issue, heaterName: heaterName)
        case .warning(let issue):
            kind = .warning
            title = Self.title(check.id)
            detail = Self.detail(issue, heaterName: heaterName) + " " + String(localized: "Tick to start anyway.")
        case .confirm:
            kind = .confirm
            title = Self.prompt(check.id)
            detail = Self.hint(check.id, hasCamera: hasCamera, fileMaterial: fileMaterial, loadedMaterial: loadedMaterial)
        }
    }

    /// The person ticks this row before the print can start.
    var needsTick: Bool { kind == .warning || kind == .confirm }

    var symbol: String {
        switch kind {
        case .passed: "checkmark.circle.fill"
        case .failed: "xmark.octagon.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .confirm: "hand.raised"
        }
    }

    /// The state in words, for VoiceOver beside the symbol.
    var state: String {
        switch kind {
        case .passed: String(localized: "Passed")
        case .failed: String(localized: "Failed")
        case .warning: String(localized: "Warning")
        case .confirm: String(localized: "For you to check")
        }
    }

    // MARK: Words

    static func title(_ id: PreflightCheck.ID) -> String {
        switch id {
        case .printerReady: String(localized: "Printer Ready")
        case .heatersIdle: String(localized: "Heaters Off")
        case .bedClear: String(localized: "Bed Clear")
        case .filamentLoaded: String(localized: "Filament Loaded")
        case .nozzle: String(localized: "Nozzle")
        case .material: String(localized: "Material")
        case .bedSize: String(localized: "Bed Size")
        case .printerHealth: String(localized: "Printer Health")
        }
    }

    /// What the person says is true when they tick it.
    static func prompt(_ id: PreflightCheck.ID) -> String {
        switch id {
        case .bedClear: String(localized: "The bed is clear")
        case .filamentLoaded: String(localized: "Filament is loaded")
        default: title(id)
        }
    }

    static func hint(_ id: PreflightCheck.ID, hasCamera: Bool, fileMaterial: String?, loadedMaterial: String?) -> String? {
        switch id {
        case .bedClear: hasCamera
            ? String(localized: "Check the latest picture: nothing on the bed from the last print.")
            : String(localized: "Nothing on the bed from the last print.")
        case .filamentLoaded: fileMaterial.map { String(localized: "This file needs \($0).") }
            ?? loadedMaterial.map { String(localized: "Recorded as loaded: \($0).") }
        default: nil
        }
    }

    static func detail(_ issue: PreflightCheck.Issue, heaterName: (Heater.ID) -> String) -> String {
        switch issue {
        case .notConnected: return String(localized: "Not connected to the printer.")
        case .firmware(let state): return state.message ?? String(localized: "The printer's firmware isn't ready.")
        case .firmwareUnknown: return String(localized: "The printer doesn't say whether it's ready.")
        case .busy(let state): return state == .paused
            ? String(localized: "A print is paused on the printer.")
            : String(localized: "The printer is printing something else.")
        case .heating(let ids): return String(localized: "Already heating: \(ids.map(heaterName).joined(separator: ", ")).")
        case .nozzleMismatch(let file, let fitted): return String(localized: "The file is for a \(file.formatted()) mm nozzle; the printer has \(fitted.formatted()) mm. Re-slice, or update the printer in Settings › Printers.")
        case .nozzleUnrecorded(let file): return String(localized: "The file is for a \(file.formatted()) mm nozzle; no nozzle is recorded for this printer.")
        case .materialMismatch(let file, let loaded): return String(localized: "The file is for \(file); \(loaded) is loaded.")
        case .materialUnrecorded(let file): return String(localized: "The file is for \(file); nothing is recorded as loaded.")
        case .bedTooSmall(let width, let depth, let printer): return String(localized: "The file was sliced for a \(width.formatted()) × \(depth.formatted()) mm bed; this printer's is \(printer.x.formatted()) × \(printer.y.formatted()) mm.")
        case .health(let concerns): return concerns.map(DoctorText.concern).joined(separator: " ")
        }
    }
}
