// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The first launch's welcome: the brand's own art as the hero (the printed mark), a large title
/// and what the app is for, the features as icon-tile rows that rise in one after another, the
/// privacy note (rule 26), and Continue full width at the bottom with an optional quieter choice
/// under it (rules 23 and 24).
///
/// It's `WhatsNewSheet`'s parts with a view for the hero: What's New's hero is a symbol tile,
/// and the welcome's is art no symbol can stand for. The hero is framed square at a size that
/// follows Dynamic Type; give it something that fits a square, such as `PrintedMark()`, which
/// plays once as the welcome appears. The rows wait for nothing: they rise in as the hero plays,
/// and everything is there at once with Reduce Motion.
///
/// Show it as the first screen, or in a sheet with `interactiveDismissDisabled()`: a first
/// launch ends with its own button, never a swipe.
public struct WelcomeScreen<Hero: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let features: [WhatsNewSheet.Feature]
    private let note: WhatsNewSheet.Note?
    private let continueTitle: Text
    private let secondary: FlowAction?
    private let onContinue: () -> Void
    private let hero: Hero
    @ScaledMetric(relativeTo: .largeTitle) private var scaledHero: Double = Self.heroSide
    /// The hero's side as designed; it grows with Dynamic Type to half as large again, so at the
    /// accessibility sizes the words keep the room.
    private static var heroSide: Double { 128 }
    @State private var shown = false

    /// - Parameters:
    ///   - subtitle: what the app is for, in a line.
    ///   - note: what stays on the device (rule 26).
    ///   - secondary: the quieter choice under Continue, drawn as text.
    ///   - hero: the art at the top, framed square.
    public init(title: Text, subtitle: Text? = nil, features: [WhatsNewSheet.Feature], note: WhatsNewSheet.Note? = nil,
                continueTitle: Text, secondary: FlowAction? = nil, onContinue: @escaping () -> Void,
                @ViewBuilder hero: () -> Hero) {
        self.title = title
        self.subtitle = subtitle
        self.features = features
        self.note = note
        self.continueTitle = continueTitle
        self.secondary = secondary
        self.onContinue = onContinue
        self.hero = hero()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                VStack(spacing: Tokens.Spacing.m) {
                    hero
                        .frame(width: min(scaledHero, Self.heroSide * 1.5), height: min(scaledHero, Self.heroSide * 1.5))
                    FlowHeader(hero: nil, title: title, subtitle: subtitle)
                }
                .padding(.top, Tokens.Spacing.xxl)
                ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                    FeatureRow(feature: feature, openTitle: nil)
                        .revealed(shown, order: index)
                }
                if let note {
                    NoteRow(note: note)
                        .revealed(shown, order: features.count)
                }
            }
            .padding(.horizontal, Tokens.Spacing.xl)
            .padding(.bottom, Tokens.Spacing.l)
            .frame(maxWidth: WhatsNewSheet.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .stickyBar(.bottom, spacing: nil) {
            FlowButtons(primary: FlowAction(continueTitle, action: onContinue), secondary: secondary)
        }
        .onAppear { shown = true }
    }
}

#Preview("Welcome") {
    WelcomeScreen(title: Text(verbatim: "Welcome to Thingforge"),
                  subtitle: Text(verbatim: "Find, make and print things."),
                  features: [
                      .init(id: "discover", title: Text(verbatim: "Discover"), detail: Text(verbatim: "Models from the sites you use."),
                            systemImage: "sparkles", color: .orange),
                      .init(id: "print", title: Text(verbatim: "Print"), detail: Text(verbatim: "Watch and control your printer."),
                            systemImage: "printer.fill", color: .blue),
                  ],
                  note: .init(Text(verbatim: "Your models stay on this iPhone."), systemImage: "hand.raised.fill"),
                  continueTitle: Text(verbatim: "Continue")) {} hero: {
        PrintedMark()
    }
}
