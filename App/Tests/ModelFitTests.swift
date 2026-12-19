// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Testing
@testable import Forge

/// Whether a model fits the printer, in words and a symbol (UI-42), with "turned" the kit lacks.
@Suite("Model fit")
struct ModelFitTests {
    private static let bed = (name: "Ender 3 Pro", volume: Dimensions(x: 220, y: 220, z: 250))

    @Test func fits() {
        let fit = ModelFit(size: Dimensions(x: 100, y: 80, z: 40), bed: Self.bed)
        #expect(fit.verdict == .fits)
        #expect(fit.value == "Fits")
        #expect(fit.systemImage == "checkmark.circle")
        #expect(fit.tone == .positive)
        #expect(fit.line == "Fits Ender 3 Pro (220 × 220 × 250 mm)")
    }

    @Test func fitsTurned() {
        let fit = ModelFit(size: Dimensions(x: 100, y: 230, z: 40), bed: (name: "Mini", volume: Dimensions(x: 240, y: 120, z: 200)))
        #expect(fit.verdict == .fitsTurned)
        #expect(fit.value == "Fits Turned")
        #expect(fit.systemImage == "rotate.right")
        #expect(fit.line == "Fits Mini turned 90° on the bed")
    }

    @Test func tooBig() {
        let fit = ModelFit(size: Dimensions(x: 300, y: 80, z: 40), bed: Self.bed)
        #expect(fit.verdict == .tooBig)
        #expect(fit.value == "Too Big")
        #expect(fit.systemImage == "exclamationmark.triangle")
        #expect(fit.tone == .caution)
        #expect(fit.line == "Bigger than Ender 3 Pro (220 × 220 × 250 mm): scale it down on the plate")
    }

    @Test func noPrinter() {
        let fit = ModelFit(size: Dimensions(x: 10, y: 10, z: 10), bed: nil)
        #expect(fit.verdict == nil && fit.value == nil && fit.systemImage == nil && fit.tone == nil)
        #expect(fit.line == "Add a printer with its build volume to see whether models fit.")
    }

    @Test func noSize() {
        let fit = ModelFit(size: nil, bed: Self.bed)
        #expect(fit.verdict == nil && fit.value == nil)
        #expect(fit.line == "The source doesn't give a size; the plate shows it once the model is on it.")
    }
}
