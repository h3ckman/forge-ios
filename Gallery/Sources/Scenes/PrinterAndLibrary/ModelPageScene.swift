// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A model's page: its pictures full bleed under the bar with glass controls floating over them
/// (rule 7), the two actions first, its facts as chips and marks, the license, a description
/// collapsed to three lines, then its files. As the name scrolls under the bar it moves into it,
/// and the bar's edge effect softens the page under it.
struct SceneModelPage: View {
    let model: Samples.Model
    let context: EntryContext
    @State private var showsTitle = false
    @State private var picture = 0
    @State private var inLibrary = false
    @State private var liked = false
    @Environment(\.forgeMotion) private var motion

    /// The pictures take this share of the screen's height.
    private static let mediaShare = 0.55

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                media
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    titles
                    actions
                    facts
                    license
                    ExpandableText(Text(context.text(Samples.description(of: model))), lineLimit: 3,
                                   more: Text(context.text("More")))
                        .accessibilityIdentifier(context.id("description"))
                    files
                }
                .padding(Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.xxxl * 2)
                .frame(maxWidth: Tokens.Layout.Width.medium)
                .frame(maxWidth: .infinity)
            }
        }
        .ignoresSafeArea(edges: .top)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y > geometry.containerSize.height * Self.mediaShare - Tokens.Size.hitTarget * 2
        } action: { _, past in
            withAnimation(motion.resolve(.forge())) { showsTitle = past }
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(context.text(model.name))
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(context.text(model.name))
                    .textRole(.header)
                    .font(.headline)
                    .lineLimit(1)
                    .opacity(showsTitle ? 1 : 0)
                    .accessibilityHidden(!showsTitle)
            }
            ToolbarItem(placement: .primaryAction) {
                Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
            }
            ToolbarItem(placement: .primaryAction) {
                Menu(context.text("More"), systemImage: "ellipsis") {
                    Button(context.text("Add to Collection…"), systemImage: "rectangle.stack.badge.plus") {}
                    Button(context.text("Open the Source Page"), systemImage: "safari") {}
                    Divider()
                    Button(context.text("Report a Problem"), systemImage: "exclamationmark.bubble") {}
                }
                .accessibilityIdentifier(context.id("more"))
            }
        }
    }

    // MARK: Media

    private var media: some View {
        TabView(selection: $picture) {
            CollectionArt.ModelThumbnail(model: model)
                .accessibilityLabel(Text(context.text("A render of \(model.name)")))
                .tag(0)
            CollectionArt.CameraStill(color: model.color, progress: 0.8)
                .accessibilityLabel(Text(context.text("\(model.name), printing")))
                .tag(1)
            GeneratedArt(ArtRecipe(motif: .wireframe, seed: UInt64(model.grams), color: .blue),
                         label: Text(context.text("\(model.name) as a mesh")))
                .tag(2)
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .containerRelativeFrame(.vertical) { height, _ in height * Self.mediaShare }
        .overlay(alignment: .top) {
            MediaScrim(.top, strength: 0.4)
                .frame(height: Tokens.Size.hitTarget * 3)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            GlassEffectContainer(spacing: Tokens.Spacing.s) {
                HStack(spacing: Tokens.Spacing.s) {
                    Button(context.text("View in 3D"), systemImage: "rotate.3d") { picture = 2 }
                        .accessibilityIdentifier(context.id("view-3d"))
                    Button(liked ? context.text("Unlike") : context.text("Like"), systemImage: liked ? "heart.fill" : "heart") {
                        liked.toggle()
                    }
                    .contentTransition(.symbolEffect(.replace))
                    .sensoryFeedback(.impact(weight: .light), trigger: liked)
                    .accessibilityIdentifier(context.id("like"))
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
            }
            .padding(Tokens.Spacing.l)
            .padding(.bottom, Tokens.Spacing.l)
        }
        .clipped()
        .accessibilityIdentifier(context.id("media"))
    }

    // MARK: Words and actions

    private var titles: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Text(context.text(model.name, long: "\(model.name), remixed with a longer name"))
                .textRole(.title)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text(context.text("by \(model.author)"))
                .textRole(.body)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var actions: some View {
        VStack(spacing: Tokens.Spacing.s) {
            NavigationLink {
                BuildPlate(parts: [PlatePart(id: model.id, shape: .box(width: 40, depth: 40, height: 30), center: CGPoint(x: 110, y: 110),
                                             color: model.color)])
                    .ignoresSafeArea()
                    .navigationTitle(context.text("Plate"))
                    .toolbarTitleDisplayMode(.inline)
            } label: {
                Label(context.text("Open on the Plate"), systemImage: "square.stack.3d.up")
            }
            .actionButton(.primary, fillsWidth: true)
                .accessibilityIdentifier(context.id("open-plate"))
            Button(inLibrary ? context.text("In Library") : context.text("Add to Library"),
                   systemImage: inLibrary ? "checkmark" : "plus") {
                inLibrary.toggle()
            }
            .actionButton(.secondary, fillsWidth: true)
            .contentTransition(.symbolEffect(.replace))
            .sensoryFeedback(.success, trigger: inLibrary) { _, added in added }
            .accessibilityIdentifier(context.id("add-library"))
        }
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            MetricStrip {
                MetricChip(Text(context.text("Print time")), value: Text(context.sceneDuration(minutes: model.minutes)),
                           systemImage: "clock")
                MetricChip(Text(context.text("Filament")), value: Text(context.number(Double(model.grams))), unit: Text(verbatim: "g"),
                           systemImage: "scalemass")
                MetricChip(Text(context.text("Material")), value: Text(verbatim: model.material), systemImage: "circle.circle")
                MetricChip(Text(context.text("Layers")), value: Text(context.length(0.2)), systemImage: "square.stack.3d.up")
            }
            CardMarks(collectionMarks(model, context: context, fit: true))
        }
    }

    @ViewBuilder private var license: some View {
        let terms = LicenseTerms(model.license)
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(context.text("License")).textRole(.header).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Group {
                if let url = terms.url {
                    Link(destination: url) {
                        HStack(spacing: Tokens.Spacing.s) {
                            licenseLabel(terms)
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.up.forward").foregroundStyle(.tertiary).accessibilityHidden(true)
                        }
                        .contentShape(.rect)
                    }
                    .foregroundStyle(.primary)
                    .accessibilityHint(Text(context.text("Opens the license in Safari.")))
                } else {
                    licenseLabel(terms)
                }
            }
            .inSurface(padding: Tokens.Spacing.m)
        }
        .accessibilityIdentifier(context.id("license"))
    }

    private func licenseLabel(_ terms: LicenseTerms) -> some View {
        IconTileRow(Text(verbatim: model.license), subtitle: Text(context.text(terms.summary)), systemImage: "c.circle",
                    color: .gray)
    }

    private var files: some View {
        let files = Samples.files(of: model)
        return VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(context.text("Files")).textRole(.header).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(files.enumerated()), id: \.offset) { index, file in
                    LabeledContent {
                        Text(Int64(file.kilobytes * 1_024).formatted(.byteCount(style: .file).locale(context.conditions.locale)))
                            .textRole(.number)
                            .monospacedDigit()
                    } label: {
                        Label {
                            Text(verbatim: file.name).textRole(.body).lineLimit(1)
                        } icon: {
                            Image(systemName: file.systemImage).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.m)
                    .padding(.vertical, Tokens.Spacing.s)
                    if index < files.count - 1 { Divider().padding(.leading, Tokens.Spacing.m) }
                }
            }
            .inSurface(padding: 0)
        }
        .accessibilityIdentifier(context.id("files"))
    }
}

/// What a sample license lets people do, in a line, and where its full text lives.
private struct LicenseTerms {
    let summary: String
    let url: URL?

    init(_ license: String) {
        switch license {
        case "CC0":
            summary = "No conditions: print, change and sell it"
            url = URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")
        case "CC BY 4.0":
            summary = "Share and remix it, with credit"
            url = URL(string: "https://creativecommons.org/licenses/by/4.0/")
        case "CC BY-SA 4.0":
            summary = "Share and remix it, with credit, under the same license"
            url = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")
        case "CC BY-NC 4.0":
            summary = "Share and remix it, with credit, but not for sale"
            url = URL(string: "https://creativecommons.org/licenses/by-nc/4.0/")
        case "MIT":
            summary = "Do anything with it, keeping its notice"
            url = URL(string: "https://opensource.org/license/mit")
        default:
            summary = "Your own capture: it's yours to use"
            url = nil
        }
    }
}
