// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Thingforge's own symbols: the printing things SF Symbols doesn't have, and the flat
/// Thingforge glyph. They're custom-symbol templates (forge `design/icons/`, rule 37) compiled
/// into ForgeUI's asset catalog, so they take every symbol modifier Apple's do: weight and
/// scale from the font, rendering modes, variable color and symbol effects.
///
/// ```swift
/// Image(ForgeSymbol.spool)
///     .symbolRenderingMode(.palette)
///     .foregroundStyle(.secondary, filament.color)
/// Image(ForgeSymbol.layers, variableValue: progress)
/// Label("Bed Mesh", forgeSymbol: .bedMesh)
/// ```
public enum ForgeSymbol: String, CaseIterable, Identifiable, Sendable {
    case nozzle = "forge.nozzle"
    case hotEnd = "forge.hotend"
    case printHead = "forge.printhead"
    case bed = "forge.bed"
    case buildPlate = "forge.buildplate"
    case spool = "forge.spool"
    case filament = "forge.filament"
    case layers = "forge.layers"
    case extruder = "forge.extruder"
    case caliper = "forge.caliper"
    case bedMesh = "forge.bedmesh"
    case zOffset = "forge.zoffset"
    case support = "forge.support"
    case infill = "forge.infill"
    case brim = "forge.brim"
    case firstLayer = "forge.firstlayer"
    case gcodeFile = "forge.gcode"
    case modelFile = "forge.modelfile"
    case scan = "forge.scan"
    case enclosure = "forge.enclosure"
    /// The Thingforge glyph, anvil and spark, for the Settings header, About, What's New and
    /// empty states. Draw it flat in one color (monochrome); palette can give the spark its own
    /// color. It's the brand: not licensed with the domain symbols (forge `design/icons/README.md`).
    case thingforge = "forge.thingforge"

    public var id: String { rawValue }

    /// The domain symbols, without the brand glyph.
    public static var domain: [ForgeSymbol] { allCases.filter { $0 != .thingforge } }

    /// The asset name in ForgeUI's bundle.
    public var name: String { rawValue }

    /// What it shows, for lists and pickers.
    public var title: String {
        switch self {
        case .nozzle: String(localized: "Nozzle", bundle: .module, comment: "Custom symbol name")
        case .hotEnd: String(localized: "Hot End", bundle: .module, comment: "Custom symbol name")
        case .printHead: String(localized: "Print Head", bundle: .module, comment: "Custom symbol name")
        case .bed: String(localized: "Heated Bed", bundle: .module, comment: "Custom symbol name")
        case .buildPlate: String(localized: "Build Plate", bundle: .module, comment: "Custom symbol name")
        case .spool: String(localized: "Spool", bundle: .module, comment: "Custom symbol name")
        case .filament: String(localized: "Filament", bundle: .module, comment: "Custom symbol name")
        case .layers: String(localized: "Layers", bundle: .module, comment: "Custom symbol name")
        case .extruder: String(localized: "Extruder", bundle: .module, comment: "Custom symbol name")
        case .caliper: String(localized: "Caliper", bundle: .module, comment: "Custom symbol name")
        case .bedMesh: String(localized: "Bed Mesh", bundle: .module, comment: "Custom symbol name")
        case .zOffset: String(localized: "Z Offset", bundle: .module, comment: "Custom symbol name")
        case .support: String(localized: "Supports", bundle: .module, comment: "Custom symbol name")
        case .infill: String(localized: "Infill", bundle: .module, comment: "Custom symbol name")
        case .brim: String(localized: "Brim", bundle: .module, comment: "Custom symbol name")
        case .firstLayer: String(localized: "First Layer", bundle: .module, comment: "Custom symbol name")
        case .gcodeFile: String(localized: "G-code File", bundle: .module, comment: "Custom symbol name")
        case .modelFile: String(localized: "Model File", bundle: .module, comment: "Custom symbol name")
        case .scan: String(localized: "Scan", bundle: .module, comment: "Custom symbol name")
        case .enclosure: String(localized: "Enclosure", bundle: .module, comment: "Custom symbol name")
        case .thingforge: String(localized: "Thingforge", bundle: .module, comment: "The app's glyph; the brand name, not translated")
        }
    }

    /// What each hierarchical level draws, primary first. Hierarchical rendering dims the
    /// secondary level; palette rendering gives each level its own style, in this order
    /// (`.foregroundStyle(.secondary, filament.color)` on the spool colors the filament).
    public var levels: [String] {
        switch self {
        case .nozzle: ["body", "melt"]
        case .hotEnd: ["body", "heat sink and heater"]
        case .printHead: ["head", "rails and bead"]
        case .bed: ["bed", "heat"]
        case .buildPlate: ["plate", "part"]
        case .spool: ["spool", "filament"]
        case .filament: ["strand", "cut end"]
        case .layers: ["layers"]
        case .extruder: ["gears", "filament"]
        case .caliper: ["caliper", "scale"]
        case .bedMesh: ["frame", "mesh"]
        case .zOffset: ["nozzle and bed", "gap"]
        case .support: ["part", "supports"]
        case .infill: ["wall", "infill"]
        case .brim: ["part", "brim"]
        case .firstLayer: ["nozzle and bed", "first layer"]
        case .gcodeFile: ["document", "G"]
        case .modelFile: ["document", "model"]
        case .scan: ["frame and laser", "model"]
        case .enclosure: ["cabinet", "door and light"]
        case .thingforge: ["anvil", "spark"]
        }
    }

    /// Whether a variable value lights its layers in turn: the bed's heat waves, and the
    /// layers from the bottom up.
    public var hasVariableValue: Bool { self == .bed || self == .layers }

    /// Whether the symbol loads from ForgeUI's bundle on this platform. The Gallery checks every
    /// one; a false here means the asset catalog didn't carry it.
    public var isAvailable: Bool {
        #if canImport(UIKit)
        UIImage(named: rawValue, in: .module, with: nil) != nil
        #elseif canImport(AppKit)
        Bundle.module.image(forResource: rawValue) != nil
        #else
        false
        #endif
    }

    /// The symbols that don't load, if any.
    public static var unavailable: [ForgeSymbol] { allCases.filter { !$0.isAvailable } }
}

public extension Image {
    /// One of Thingforge's own symbols, from ForgeUI's bundle.
    init(_ symbol: ForgeSymbol) {
        self.init(symbol.rawValue, bundle: .module, label: Text(symbol.title))
    }

    /// One of Thingforge's own symbols with a variable value from 0 to 1, which lights its
    /// layers in turn (`ForgeSymbol.hasVariableValue`).
    init(_ symbol: ForgeSymbol, variableValue: Double?) {
        self.init(symbol.rawValue, variableValue: variableValue, bundle: .module, label: Text(symbol.title))
    }
}

public extension Label where Title == Text, Icon == Image {
    /// A label with one of Thingforge's own symbols.
    init(_ titleKey: LocalizedStringKey, forgeSymbol: ForgeSymbol) {
        self.init { Text(titleKey) } icon: { Image(forgeSymbol) }
    }

    /// A label with one of Thingforge's own symbols, for text that's already a `Text`.
    init(_ title: Text, forgeSymbol: ForgeSymbol) {
        self.init { title } icon: { Image(forgeSymbol) }
    }
}

#Preview("Custom symbols") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))], spacing: Tokens.Spacing.l) {
            ForEach(ForgeSymbol.allCases) { symbol in
                VStack(spacing: Tokens.Spacing.xs) {
                    Image(symbol).font(.title).symbolRenderingMode(.hierarchical).foregroundStyle(.tint)
                    Text(symbol.title).font(.caption2)
                }
            }
        }
        .padding()
    }
}
