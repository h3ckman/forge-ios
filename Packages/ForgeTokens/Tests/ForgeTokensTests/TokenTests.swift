// SPDX-License-Identifier: MPL-2.0
import Testing
import ForgeTokens

@Test func layoutClassesUseAndroidBreakpoints() {
    #expect(Tokens.Layout.Width.medium == 600)
    #expect(Tokens.Layout.Width.expanded == 840)
    #expect(Tokens.Layout.Width.large == 1200)
    #expect(Tokens.Layout.Height.compact == 480)
}

@Test func spacingIsOnTheFourPointGrid() {
    for value in [Tokens.Spacing.xs, Tokens.Spacing.s, Tokens.Spacing.m, Tokens.Spacing.l, Tokens.Spacing.xl,
                  Tokens.Spacing.xxl, Tokens.Spacing.xxxl] {
        #expect(value.truncatingRemainder(dividingBy: 4) == 0)
    }
}

@Test func printerDoneAndErrorFollowTheStatusColors() {
    #expect(Tokens.Color.Printer.done == Tokens.Color.Status.success)
    #expect(Tokens.Color.Printer.error == Tokens.Color.Status.critical)
}

@Test func adaptiveColorPicksTheAppearance() {
    let color = Tokens.Color.accent
    #expect(color.resolved(dark: false, increasedContrast: false) == color.light)
    #expect(color.resolved(dark: true, increasedContrast: false) == color.dark)
    #expect(color.resolved(dark: false, increasedContrast: true) == color.lightIncreasedContrast)
    #expect(color.resolved(dark: true, increasedContrast: true) == color.darkIncreasedContrast)
}

/// The feature colors match SlicerKit's `GCodePreview.Palette.standard`, keyed by
/// GCodeKit's `Feature` raw values, so the app can pass them as its palette.
@Test func gcodeFeaturesMatchSlicerKit() {
    let expected = [
        "outerWall": "#ff8a1f", "innerWall": "#f2c318", "overhangWall": "#2f7fe0", "sparseInfill": "#a3283c",
        "solidInfill": "#9440cc", "topSurface": "#e8344e", "bottomSurface": "#6b5bd8", "bridge": "#5a8db8",
        "internalBridge": "#82aacb", "gapFill": "#f0f0f0", "ironing": "#f08a7e", "skirt": "#28a69f", "brim": "#1e8a84",
        "support": "#3ec43e", "supportInterface": "#1f7a30", "supportTransition": "#62a862", "primeTower": "#a9d6a3",
        "custom": "#8e8e93",
    ]
    #expect(Tokens.GCode.Feature.byName.mapValues(\.hex) == expected)
    #expect(Tokens.GCode.travel.hex == "#2e86ff")
    #expect(Tokens.GCode.Gradient.all.count == 5)
    #expect(Tokens.GCode.Tool.all.count == 8)
}

@Test func typeRolesMapToSystemStyles() {
    #expect(Tokens.Typography.numeric.tabularNumbers)
    #expect(Tokens.Typography.title.appleStyle == .title2)
    #expect(Tokens.Motion.Duration.holdToConfirm == 1)
}
