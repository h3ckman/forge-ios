// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A model page's pictures, full bleed under the bar (`scene.model-page`): pages from
/// `ModelMedia`, with View in 3D on glass at the bottom trailing corner unless the page shows art.
/// A picture that fails to load is reported, so the next one, or the next rung, takes its place.
struct ModelMediaView: View {
    let pages: [ModelMedia.Page]
    let title: String
    let work: ModelPageWork
    /// The share of the screen's height the pictures take.
    let share: Double
    let zoom: Namespace.ID
    /// View in 3D, when it sits over the pictures.
    let viewIn3D: (() -> Void)?
    let failed: (URL) -> Void
    @State private var selection = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TabView(selection: $selection) {
            ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                Color.clear
                    .overlay { picture(page) }
                    .clipped()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label(page, index: index))
                    .accessibilityAddTraits(.isImage)
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: pages.count > 1 ? .always : .never))
        .containerRelativeFrame(.vertical) { height, _ in height * share }
        .background(.fill.tertiary)
        .overlay(alignment: .top) {
            MediaScrim(.top, strength: 0.4)
                .frame(height: Tokens.Size.hitTarget * 3)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            if let viewIn3D { viewButton(viewIn3D) }
        }
        .clipped()
        .onChange(of: pages.count) { if selection >= pages.count { selection = 0 } }
        .accessibilityIdentifier("model.media")
    }

    @ViewBuilder private func picture(_ page: ModelMedia.Page) -> some View {
        switch page {
        case .photo(let url, let thumbnail):
            AsyncImage(url: url, transaction: Transaction(animation: .default)) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFill()
                case .failure: Color.clear.onAppear { failed(url) }
                default: loading(thumbnail)
                }
            }
        case .render(let url):
            AsyncImage(url: url, transaction: Transaction(animation: .default)) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFit().padding(Tokens.Spacing.xl)
                case .failure: Color.clear.onAppear { failed(url) }
                default: ProgressView()
                }
            }
        case .device:
            if case .ready(let image) = work.deviceRender {
                Image(uiImage: image).resizable().scaledToFit().padding(Tokens.Spacing.xl)
            } else {
                ProgressView()
            }
        case .art(let recipe):
            GeneratedArt(recipe)
        }
    }

    /// The source's thumbnail while the full picture loads, else a spinner.
    @ViewBuilder private func loading(_ thumbnail: URL?) -> some View {
        if let thumbnail {
            AsyncImage(url: thumbnail) { $0.resizable().scaledToFill() } placeholder: { ProgressView() }
        } else {
            ProgressView()
        }
    }

    private func label(_ page: ModelMedia.Page, index: Int) -> Text {
        switch page {
        case .photo:
            Text("Picture \(index + 1) of \(pages.count) of \(title)", tableName: "Discover",
                 comment: "Model page: VoiceOver label of a photo; its number, how many, the model's name")
        case .render, .device:
            Text("A render of \(title)", tableName: "Discover", comment: "Model page: VoiceOver label of a render")
        case .art:
            Text("Art for \(title)", tableName: "Discover", comment: "Model page: VoiceOver label of the art drawn when there's no picture")
        }
    }

    private func viewButton(_ action: @escaping () -> Void) -> some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            Button(action: action) {
                let label = Label(String(localized: "View in 3D", table: "Discover", comment: "Model page: opens the 3D viewer"),
                                  systemImage: "rotate.3d")
                // At the accessibility sizes the title would cover the picture; the large content
                // viewer shows it on a long press.
                if typeSize.isAccessibilitySize { label.labelStyle(.iconOnly) } else { label.labelStyle(.titleAndIcon) }
            }
            .buttonStyle(.glass)
            .accessibilityShowsLargeContentViewer()
            .zoomSource(id: ModelViewerCoverView.zoomID, in: zoom)
            .accessibilityIdentifier("model.view-3d")
        }
        .padding(Tokens.Spacing.l)
        .padding(.bottom, Tokens.Spacing.l)
    }
}
