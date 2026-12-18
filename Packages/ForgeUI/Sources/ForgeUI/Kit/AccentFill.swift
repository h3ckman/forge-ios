// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The ember behind words (forge's `color.accentFill`): the fill of prominent buttons, under the
// system's white label. In Light it's the accent; in Dark and with Increase Contrast it's darker
// than the accent, so the label keeps its contrast (UI-41) while the accent stays light for tinted
// text. The asset catalog's `AccentFill` color set carries the four appearances, so views never
// branch on them (UI-53).

public extension EnvironmentValues {
    /// The fill behind words on the accent, as a `Color`: the asset catalog's `AccentFill` under
    /// the app's own accent, or the person's accent when they chose one (`.appAppearance(_:)`).
    @Entry var accentFillColor: Color = .assetAccentFill
}

public extension Color {
    /// The app's `AccentFill` from its asset catalog, as a concrete color.
    static let assetAccentFill = Color("AccentFill", bundle: .main)
}

/// The accent's fill as a shape style: it resolves to `\.accentFillColor`, so it follows the
/// accent a person chose as `.tint` does. Apply it on the prominent control only (UI-53):
/// `.buttonStyle(.borderedProminent).tint(.accentFill)`.
public struct AccentFillShapeStyle: ShapeStyle {
    public init() {}

    public func resolve(in environment: EnvironmentValues) -> Color {
        environment.accentFillColor
    }
}

public extension ShapeStyle where Self == AccentFillShapeStyle {
    /// The ember behind words (`AccentFillShapeStyle`).
    static var accentFill: AccentFillShapeStyle { AccentFillShapeStyle() }
}

/// Which of iOS's prominent styles a prominent button takes.
public enum ProminentButton: Sendable {
    /// `.borderedProminent`, in content.
    case bordered
    /// `.glassProminent`, on the control layer (UI-33): a toolbar's one prominent action, a
    /// floating control.
    case glass
}

public extension View {
    /// Tints this view with the accent's fill: `.tint(.accentFill)`. SwiftUI's own `tint(_:)` is
    /// generic over its shape style, which can't name a static member, so this spells it.
    func tint(_ fill: AccentFillShapeStyle) -> some View {
        tint(Optional(fill))
    }

    /// iOS's prominent button style for `kind`, filled with the accent's fill so its white label
    /// keeps its contrast in every appearance. The kit's and the Gallery's prominent buttons go
    /// through it (`SourceLintTests.noRawProminentButtons`); native entries write it out.
    @ViewBuilder func prominentButton(_ kind: ProminentButton = .bordered) -> some View {
        switch kind {
        case .bordered: buttonStyle(.borderedProminent).tint(.accentFill)
        case .glass: buttonStyle(.glassProminent).tint(.accentFill)
        }
    }
}
