// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The Gallery's home screen icons. Only Default ships now; Light, Dark and Mono come from
/// forge `tools/icons/build.py` in Phase 0b, as alternate icons named by their raw values.
enum AppIconChoice: String, CaseIterable, Identifiable {
    case standard, light, dark, mono
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .standard: "Default"
        case .light: "Light"
        case .dark: "Dark"
        case .mono: "Mono"
        }
    }

    /// The alternate icon's name, nil for the primary icon.
    var alternateName: String? { self == .standard ? nil : "Gallery-\(rawValue.capitalized)" }

    var isAvailable: Bool { self == .standard }

    @MainActor static var current: AppIconChoice {
        let name = UIApplication.shared.alternateIconName
        return allCases.first { $0.alternateName == name } ?? .standard
    }
}

/// Settings › App Icon: a grid of icon cards, a check on the one in use.
struct AppIconSettings: View {
    @Binding var choice: AppIconChoice
    @State private var failure: String?

    private let columns = [GridItem(.adaptive(minimum: 88), spacing: Tokens.Spacing.l, alignment: .top)]

    var body: some View {
        Form {
            Section {
                LazyVGrid(columns: columns, spacing: Tokens.Spacing.l) {
                    ForEach(AppIconChoice.allCases) { icon in
                        Button {
                            Task { await choose(icon) }
                        } label: {
                            IconCard(icon: icon, isCurrent: icon == choice)
                        }
                        .buttonStyle(.plain)
                        .disabled(!icon.isAvailable)
                        .accessibilityIdentifier("settings.appIcon.\(icon.rawValue)")
                    }
                }
                .padding(.vertical, Tokens.Spacing.s)
            } footer: {
                if let failure {
                    Text("iOS didn't change the icon: \(failure)")
                } else {
                    Text("Light, Dark and Mono arrive in Phase 0b, built by forge's icon tool. iOS confirms a change with an alert of its own.")
                }
            }

            Section {
                NavigationLink {
                    IconTemplatesPage()
                } label: {
                    Label("Templates", systemImage: "square.grid.3x3.square")
                }
                .accessibilityIdentifier("settings.appIcon.templates")
                NavigationLink {
                    IconMakerPage()
                } label: {
                    Label("Make Your Own", systemImage: "paintpalette")
                }
                .accessibilityIdentifier("settings.appIcon.maker")
            } header: {
                Text("More Icons")
            } footer: {
                Text("Templates are ready-made versions of the Gallery's icon; Make Your Own builds one from its parts. Both preview here now, and become home screen icons in Phase 0b.")
            }
        }
        .navigationTitle("App Icon")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func choose(_ icon: AppIconChoice) async {
        guard icon.isAvailable, icon != choice else { return }
        guard UIApplication.shared.alternateIconName != icon.alternateName else {
            choice = icon
            return
        }
        do {
            try await UIApplication.shared.setAlternateIconName(icon.alternateName)
            failure = nil
            choice = icon
        } catch {
            failure = error.localizedDescription
        }
    }
}

/// One icon: its picture, its name, and a check when it's the one in use.
private struct IconCard: View {
    let icon: AppIconChoice
    let isCurrent: Bool
    @ScaledMetric(relativeTo: .body) private var side = 72.0

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            IconPicture(icon: icon)
                .frame(width: side, height: side)
                .clipShape(.rect(cornerRadius: side * 0.225, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
                        .strokeBorder(.separator, lineWidth: 0.5)
                }
                .opacity(icon.isAvailable ? 1 : 0.45)
            Text(icon.name).font(.footnote)
            if icon.isAvailable {
                Image(systemName: isCurrent ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(HierarchicalShapeStyle.tertiary))
            } else {
                Text("Phase 0b")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Tokens.Spacing.xs)
                    .background(.fill.tertiary, in: .capsule)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(icon.name))
        .accessibilityValue(icon.isAvailable ? Text("") : Text("Arrives in Phase 0b"))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

/// The app's own icon for Default when iOS hands it over; otherwise the Gallery's design, four
/// rounded tiles, the last one orange, drawn in each variant's colors.
private struct IconPicture: View {
    let icon: AppIconChoice

    var body: some View {
        if icon == .standard, let image = Self.primaryIcon {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            TilesIcon(design: design)
        }
    }

    private var design: IconDesign {
        switch icon {
        case .standard, .dark: .standard
        case .light: IconDesign(top: .white, bottom: Color(white: 0.9), tile: Color(white: 0.25), accent: .orange)
        case .mono: IconDesign(top: Color(white: 0.3), bottom: Color(white: 0.12), tile: Color(white: 0.85), accent: Color(white: 0.6))
        }
    }

    /// The primary icon by its name in the Info.plist, when the asset catalog has an image
    /// for it (an Icon Composer icon may not).
    @MainActor static let primaryIcon: UIImage? = {
        guard let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any],
              let primary = icons["CFBundlePrimaryIcon"] as? [String: Any] else { return nil }
        if let name = primary["CFBundleIconName"] as? String, let image = UIImage(named: name) { return image }
        if let files = primary["CFBundleIconFiles"] as? [String], let last = files.last { return UIImage(named: last) }
        return nil
    }()
}

/// The parts of the Gallery's icon: a gradient, four rounded tiles, one of them the accent.
struct IconDesign: Equatable {
    var top: Color
    var bottom: Color
    var tile: Color
    var accent: Color
    /// Which tile is the accent, 0 to 3, reading order.
    var accentIndex = 3
    /// The tiles' corner radius as a share of their side.
    var roundness = 0.23
    /// The gap between tiles as a share of the icon's side.
    var gap = 0.055

    /// The shipping icon, from `Gallery.icon`.
    static let standard = IconDesign(top: Color(red: 0.20, green: 0.24, blue: 0.32), bottom: Color(red: 0.07, green: 0.09, blue: 0.13),
                                     tile: .white, accent: .orange)
}

/// The Gallery's icon design: a 2×2 grid of rounded tiles on a gradient.
struct TilesIcon: View {
    let design: IconDesign

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let gap = side * design.gap
            let tile = side * 0.293
            let origin = (side - tile * 2 - gap) / 2
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [design.top, design.bottom], startPoint: .top, endPoint: .bottom)
                ForEach(0..<4, id: \.self) { index in
                    RoundedRectangle(cornerRadius: tile * design.roundness, style: .continuous)
                        .fill(index == design.accentIndex ? design.accent : design.tile)
                        .frame(width: tile, height: tile)
                        .offset(x: origin + CGFloat(index % 2) * (tile + gap), y: origin + CGFloat(index / 2) * (tile + gap))
                }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// An icon as the home screen shows it: the squircle mask and a hairline edge.
struct IconFrame: View {
    let design: IconDesign
    let side: Double

    var body: some View {
        TilesIcon(design: design)
            .frame(width: side, height: side)
            .clipShape(.rect(cornerRadius: side * 0.225, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: side * 0.225, style: .continuous).strokeBorder(.separator, lineWidth: 0.5)
            }
    }
}
