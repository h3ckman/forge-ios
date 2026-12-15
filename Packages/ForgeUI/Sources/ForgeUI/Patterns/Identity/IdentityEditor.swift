// SPDX-License-Identifier: AGPL-3.0-only
import PhotosUI
import SwiftUI

/// The curated colors as a grid of swatches, the selected one ringed, as Reminders picks a
/// list's color. Each swatch is a button with the color's name, and selection is spoken as well
/// as shown (rules 42 and 43).
public struct IdentityColorPicker: View {
    @Binding private var selection: IdentityColor
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.hitTarget

    public init(selection: Binding<IdentityColor>) { _selection = selection }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: side + Tokens.Spacing.s), spacing: Tokens.Spacing.s)],
                  spacing: Tokens.Spacing.s) {
            ForEach(IdentityColor.allCases) { color in
                Button {
                    selection = color
                } label: {
                    Circle()
                        .fill(color.color.gradient)
                        .padding(Tokens.Spacing.xs)
                        .overlay {
                            if selection == color {
                                Circle().strokeBorder(.secondary, lineWidth: 3)
                            }
                        }
                        .frame(width: side, height: side)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(color.name))
                .accessibilityAddTraits(selection == color ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// The symbol grid: gray circles with the symbol, and the chosen one filled with the thing's
/// color, as Reminders picks a list's glyph.
public struct IdentitySymbolPicker: View {
    @Binding private var selection: String
    private let color: IdentityColor
    private let symbols: [String]
    @ScaledMetric(relativeTo: .body) private var side = Tokens.Size.hitTarget

    public init(selection: Binding<String>, color: IdentityColor, symbols: [String] = PersonalTouch.symbols) {
        _selection = selection
        self.color = color
        self.symbols = symbols
    }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: side + Tokens.Spacing.xs), spacing: Tokens.Spacing.xs)],
                  spacing: Tokens.Spacing.s) {
            ForEach(symbols, id: \.self) { symbol in
                let selected = selection == symbol
                Button {
                    selection = symbol
                } label: {
                    Image(systemName: symbol)
                        .font(.system(size: side * 0.42, weight: .medium))
                        .foregroundStyle(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                        .frame(width: side, height: side)
                        .background(selected ? AnyShapeStyle(color.symbolFill.gradient) : AnyShapeStyle(.fill.tertiary),
                                    in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(PersonalTouch.symbolName(symbol)))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityShowsLargeContentViewer {
                    Label { Text(PersonalTouch.symbolName(symbol)) } icon: { Image(systemName: symbol) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// The presets, as a row of small heroes to start from. Picking one replaces the whole look.
public struct IdentityPresetStrip: View {
    @Binding private var selection: PersonalTouch
    private let presets: [PersonalTouch.Preset]
    @ScaledMetric(relativeTo: .body) private var width = 104.0

    public init(selection: Binding<PersonalTouch>, presets: [PersonalTouch.Preset] = PersonalTouch.presets) {
        _selection = selection
        self.presets = presets
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Tokens.Spacing.m) {
                ForEach(presets) { preset in
                    let chosen = preset.touch == selection
                    Button {
                        selection = preset.touch
                    } label: {
                        VStack(spacing: Tokens.Spacing.xs) {
                            IdentityHero(preset.touch)
                                .frame(width: width, height: width * 0.66)
                                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                                .overlay(alignment: .bottomLeading) {
                                    IdentityBadge(preset.touch, size: .small).padding(Tokens.Spacing.xs)
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: Tokens.Radius.m)
                                        .strokeBorder(chosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 3)
                                }
                            Text(preset.name)
                                .font(.caption)
                                .foregroundStyle(chosen ? .primary : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Picks what fills the hero: generated art by category and motif with a Shuffle for the next
/// picture in the series, the person's own photo from `PhotosPicker`, or the color alone.
public struct IdentityHeroPicker: View {
    public enum Source: String, CaseIterable, Identifiable, Sendable {
        case art, photo, color
        public var id: String { rawValue }
    }

    @Binding private var touch: PersonalTouch
    @Binding private var photo: Image?
    @State private var item: PhotosPickerItem?
    @State private var category: ArtCategory
    @State private var shuffles = 0
    @State private var loadsPhoto = false
    @ScaledMetric(relativeTo: .body) private var tileHeight = 64.0

    public init(touch: Binding<PersonalTouch>, photo: Binding<Image?>) {
        _touch = touch
        _photo = photo
        _category = State(initialValue: touch.wrappedValue.art?.category ?? .printing)
    }

    private var source: Binding<Source> {
        Binding {
            switch touch.hero {
            case .art: .art
            case .photo: .photo
            case .color: .color
            }
        } set: { newValue in
            switch newValue {
            case .art: touch = touch.withHero(.art(touch.art ?? .from(category, seed: 1, color: touch.color)))
            case .photo: touch = touch.withHero(.photo)
            case .color: touch = touch.withHero(.color)
            }
        }
    }

    public var body: some View {
        Picker(selection: source) {
            Label { Text("Art", bundle: .module) } icon: { Image(systemName: "paintpalette") }.tag(Source.art)
            Label { Text("Photo", bundle: .module) } icon: { Image(systemName: "photo") }.tag(Source.photo)
            Label { Text("Color", bundle: .module) } icon: { Image(systemName: "circle.lefthalf.filled") }.tag(Source.color)
        } label: {
            Text("Hero", bundle: .module)
        }
        .pickerStyle(.segmented)

        switch touch.hero {
        case .art(let recipe): artChoices(recipe)
        case .photo: photoChoices
        case .color: EmptyView()
        }
    }

    @ViewBuilder private func artChoices(_ recipe: ArtRecipe) -> some View {
        Picker(selection: $category) {
            ForEach(ArtCategory.allCases) { category in
                Label { Text(category.name) } icon: { Image(systemName: category.systemImage) }.tag(category)
            }
        } label: {
            Text("Category", bundle: .module)
        }
        .onChange(of: category) {
            guard category != recipe.category else { return }
            touch = touch.withHero(.art(.from(category, seed: recipe.seed, color: touch.color)))
        }

        LazyVGrid(columns: [GridItem(.adaptive(minimum: tileHeight * 1.5), spacing: Tokens.Spacing.s)],
                  spacing: Tokens.Spacing.s) {
            ForEach(category.motifs) { motif in
                let chosen = recipe.motif == motif
                Button {
                    touch = touch.withHero(.art(ArtRecipe(motif: motif, seed: recipe.seed, color: touch.color)))
                } label: {
                    GeneratedArt(ArtRecipe(motif: motif, seed: recipe.seed, color: touch.color))
                        .frame(height: tileHeight)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                        .overlay {
                            RoundedRectangle(cornerRadius: Tokens.Radius.m)
                                .strokeBorder(chosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 3)
                        }
                        .overlay(alignment: .topTrailing) {
                            if chosen {
                                Image(systemName: "checkmark.circle.fill")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, .tint)
                                    .padding(Tokens.Spacing.xs)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(motif.name))
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: recipe.motif)

        Button {
            shuffles += 1
            touch = touch.withHero(.art(recipe.reseeded(Self.next(after: recipe.seed))))
        } label: {
            Label {
                Text("Shuffle", bundle: .module)
            } icon: {
                Image(systemName: "die.face.5").symbolEffect(.bounce, value: shuffles)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: shuffles)
    }

    @ViewBuilder private var photoChoices: some View {
        let title = Text(photo == nil ? "Choose Photo…" : "Choose Another Photo…", bundle: .module)
        PhotosPicker(selection: $item, matching: .images, photoLibrary: .shared()) {
            Label {
                title
            } icon: {
                Image(systemName: "photo.on.rectangle.angled")
            }
        }
        .onChange(of: item) {
            guard let item else { return }
            loadsPhoto = true
            Task {
                let image = try? await item.loadTransferable(type: Image.self)
                photo = image ?? photo
                loadsPhoto = false
            }
        }
        if loadsPhoto {
            ProgressView()
        }
        if photo != nil {
            Button(role: .destructive) {
                photo = nil
                item = nil
            } label: {
                Label { Text("Remove Photo", bundle: .module) } icon: { Image(systemName: "trash") }
            }
        }
    }

    /// The next seed in a fixed series (SplitMix's step), so Shuffle walks the same pictures
    /// in the same order everywhere.
    static func next(after seed: UInt64) -> UInt64 {
        var z = seed &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return (z ^ (z >> 31)) % 1_000_000
    }
}

/// The identity editor, as a `Form` for a sheet: a live preview with the name centered under the
/// badge, then presets, color, symbol and hero, the way Home edits a room and Reminders a list.
/// While `followsName` is on, the look follows the name as it's typed; any pick turns it off,
/// and Use Look from Name turns it back on. Put it in a `TaskSheet`.
public struct PersonalTouchEditor: View {
    @Binding private var name: String
    @Binding private var touch: PersonalTouch
    @Binding private var photo: Image?
    @Binding private var followsName: Bool
    private let namePrompt: Text
    @FocusState private var nameFocused: Bool
    @ScaledMetric(relativeTo: .body) private var previewHeight = 150.0

    public init(name: Binding<String>, touch: Binding<PersonalTouch>, photo: Binding<Image?>,
                followsName: Binding<Bool>, namePrompt: Text) {
        _name = name
        _touch = touch
        _photo = photo
        _followsName = followsName
        self.namePrompt = namePrompt
    }

    /// The touch, as the person changes it: any change of theirs stops it following the name.
    private var picked: Binding<PersonalTouch> {
        Binding { touch } set: {
            followsName = false
            touch = $0
        }
    }

    public var body: some View {
        Form {
            Section {
                VStack(spacing: Tokens.Spacing.m) {
                    IdentityHero(touch, photo: photo)
                        .frame(height: previewHeight)
                        .frame(maxWidth: .infinity)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                        .overlay(alignment: .bottom) {
                            IdentityBadge(touch, size: .large)
                                .overlay { Circle().strokeBorder(.background, lineWidth: 4) }
                                .offset(y: Tokens.Spacing.xxl)
                        }
                        .padding(.bottom, Tokens.Spacing.xxl)
                        .animation(.smooth, value: touch)
                    TextField(text: $name, prompt: namePrompt) { Text("Name", bundle: .module) }
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .padding(.vertical, Tokens.Spacing.s)
                        .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.m))
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                if followsName {
                    Label { Text("The look follows the name until you pick something.", bundle: .module) }
                        icon: { Image(systemName: "wand.and.sparkles") }
                } else {
                    Button {
                        followsName = true
                        touch = .suggested(for: name)
                    } label: {
                        Label { Text("Use Look from Name", bundle: .module) } icon: { Image(systemName: "wand.and.sparkles") }
                    }
                    .font(.footnote)
                }
            }

            Section {
                IdentityPresetStrip(selection: picked)
                    .listRowInsets(EdgeInsets(top: Tokens.Spacing.m, leading: 0, bottom: Tokens.Spacing.m, trailing: 0))
                    .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
            } header: {
                Text("Presets", bundle: .module)
            }

            Section {
                IdentityColorPicker(selection: picked.color)
            } header: {
                Text("Color", bundle: .module)
            } footer: {
                Text("Tells this printer apart on cards, widgets and the Live Activity. Buttons and text keep the app's own colors.",
                     bundle: .module)
            }

            Section {
                IdentitySymbolPicker(selection: picked.symbol, color: touch.color)
            } header: {
                Text("Symbol", bundle: .module)
            }

            Section {
                IdentityHeroPicker(touch: picked, photo: $photo)
            } header: {
                Text("Hero", bundle: .module)
            } footer: {
                Text("Art is drawn on this device from a seed, so the printer keeps the same picture everywhere. A photo stays on your devices.",
                     bundle: .module)
            }
        }
        .onChange(of: name) {
            if followsName { touch = .suggested(for: name) }
        }
    }
}

private extension Binding where Value == PersonalTouch {
    /// The touch's color; art follows it.
    var color: Binding<IdentityColor> {
        Binding<IdentityColor> { wrappedValue.color } set: { wrappedValue = wrappedValue.recolored($0) }
    }

    var symbol: Binding<String> {
        Binding<String> { wrappedValue.symbol } set: { wrappedValue = wrappedValue.withSymbol($0) }
    }
}
