// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The few values the kit's styles share, named once so the same look is drawn the same way
/// everywhere (rule 49). Spacing comes from `Tokens.Spacing`; these are the rest.
public enum StyleMetrics {
    /// How strongly a color washes the capsule or chip behind its own label: a printer state's
    /// badge, a chosen chip.
    public static let tintWash = 0.15
    /// A dark scrim behind words over a picture, and with Reduce Transparency or Increase
    /// Contrast, where it has to read on its own.
    public static let scrimOpacity = 0.7
    public static let scrimOpacityHigh = 0.92
    /// A ring's stroke at the default text size: progress, a gauge, a countdown.
    public static let ringWidth = 8.0
    /// A ring's unfilled track: its fill, this faint.
    public static let ringTrack = 0.2
    /// A thin ring around a control, such as the shutter's.
    public static let thinRingWidth = 4.0
    /// The ring around a chosen tile or swatch.
    public static let selectionWidth = 3.0
    /// An outline that has to stay visible with Increase Contrast.
    public static let contrastOutline = 1.0
}
