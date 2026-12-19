// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The pages the Presentations entries present from: sample Thingforge screens with a trigger
// that presents again, so each presentation is seen over something that looks like the app.

extension PresentationsEntries {
    /// Sample models as list rows, with their full-color tiles (rule 36).
    struct ModelRows: View {
        let context: EntryContext
        var count = 5

        var body: some View {
            ForEach(Samples.models.prefix(count)) { model in
                HStack(spacing: Tokens.Spacing.m) {
                    IconTile(systemImage: model.systemImage, color: model.color, size: .small)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(context.text(model.name))
                        Text("\(context.text(model.material)) · \(model.minutes) min")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    /// The page's main button, full width at the bottom with the content under it (rule 24).
    struct BottomButton: View {
        let title: String
        let systemImage: String
        var prominent = true
        let id: String
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                Label(title, systemImage: systemImage)
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .modifier(ButtonWeight(prominent: prominent))
            .accessibilityIdentifier(id)
        }
    }

    /// Filled for the one main action, gray glass for the rest (rule 23).
    struct ButtonWeight: ViewModifier {
        let prominent: Bool

        func body(content: Content) -> some View {
            if prominent {
                content.buttonStyle(.glassProminent).tint(.accentFill)
            } else {
                content.buttonStyle(.glass)
            }
        }
    }

    /// A stand-in for the plate: the canvas color with a grid and a model on it. Ours, not a
    /// control, so it takes its colors from the canvas token.
    struct PlateCanvas: View {
        let model: Samples.Model
        var angle: Angle = .zero

        var body: some View {
            ZStack {
                Rectangle().fill(Tokens.Color.Canvas.background)
                Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                    ForEach(0..<8, id: \.self) { _ in
                        GridRow {
                            ForEach(0..<8, id: \.self) { _ in
                                Rectangle().strokeBorder(.secondary.opacity(0.25), lineWidth: 0.5)
                            }
                        }
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .padding(Tokens.Spacing.xxl)
                Image(systemName: model.systemImage)
                    .font(.system(.largeTitle))
                    .imageScale(.large)
                    .foregroundStyle(model.color)
                    .rotationEffect(angle)
                    .paced(.forge(), value: angle.degrees)
                    .accessibilityLabel(Text(model.name))
            }
            .ignoresSafeArea()
        }
    }
}

extension View {
    /// Grows a presentation out of its source when `on`, and lets it rise or fade as usual when off.
    @ViewBuilder func presentationsZoom(from id: String, in namespace: Namespace.ID, _ on: Bool) -> some View {
        if on {
            zoomTransition(from: id, in: namespace)
        } else {
            self
        }
    }
}
