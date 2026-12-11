// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SwiftUI
import Testing
@testable import ForgeUI

@Test(arguments: [(ColorScheme.light, false), (.dark, true)])
func adaptiveColorFollowsTheColorScheme(scheme: ColorScheme, dark: Bool) {
    var environment = EnvironmentValues()
    environment.colorScheme = scheme
    let expected = Tokens.Color.accent.resolved(dark: dark, increasedContrast: false)
    #expect(Tokens.Color.accent.resolve(in: environment) == Color(expected))
}

@Test func layoutThresholdsComeFromTheTokens() {
    #expect(WorkspaceLayout.mediumMinWidth == CGFloat(Tokens.Layout.Width.medium))
    #expect(WorkspaceLayout.largeMinWidth == CGFloat(Tokens.Layout.Width.large))
    #expect(WorkspaceLayout.compactHeight == CGFloat(Tokens.Layout.Height.compact))
}

@Test func everyPrinterStateHasItsOwnSymbolAndColorToken() {
    let states = PrinterStateBadge.State.allCases
    #expect(Set(states.map(\.systemImage)).count == states.count)
    #expect(PrinterStateBadge.State.heating.color == Tokens.Color.Printer.heating)
    #expect(PrinterStateBadge.State.done.color == Tokens.Color.Status.success)
}

@Test(arguments: [
    (212.4, 0.0, 300.0, 0, 212.0),
    (-5, 0, 300, 0, 0),
    (305, 0, 300, 0, 300),
    (0.2 + 0.04, 0.04, 0.32, 2, 0.24),
])
func numberEntryClampsAndRounds(value: Double, lower: Double, upper: Double, digits: Int, expected: Double) {
    #expect(NumberEntry.clamped(value, to: lower...upper, fractionDigits: digits) == expected)
}

@Test func numberEntryTreatsNonNumbersAsTheMinimum() {
    #expect(NumberEntry.clamped(.nan, to: 10...300, fractionDigits: 0) == 10)
}

@Test func sliceSummaryFormatsTimeAndFilament() {
    let english = Locale(identifier: "en_US")
    #expect(SliceSummary.time(.seconds(6_720), locale: english) == "1 hr, 52 min")
    #expect(SliceSummary.time(.seconds(42), locale: english) == "42 sec")
    let values = SliceSummary.Values(printTime: .seconds(60), filamentGrams: 18.4, filamentMeters: 6.1,
                                     slicer: "OrcaSlicer", slicerVersion: "2.5.3")
    #expect(SliceSummary.filament(values, locale: english) == "18 g")
    var metersOnly = values
    metersOnly.filamentGrams = nil
    #expect(SliceSummary.filament(metersOnly, locale: english) == "6.10 m")
    #expect(SliceSummary.slicerLine(values) == "OrcaSlicer 2.5.3")
}
