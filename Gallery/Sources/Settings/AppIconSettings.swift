// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The Gallery's home screen icons: the primary `Gallery.icon` and its alternates beside it in
/// `Gallery/Sources`, all built by forge `tools/icons/variants.py`. The alternates' names are the
/// Gallery target's `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`.
enum AppIconChoice: String, CaseIterable, Identifiable {
    case standard, light, dark, mono, nozzleDial
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .standard: "Default"
        case .light: "Light"
        case .dark: "Dark"
        case .mono: "Mono"
        case .nozzleDial: "Nozzle Dial"
        }
    }

    /// What the icon shows, for VoiceOver.
    var summary: LocalizedStringResource {
        switch self {
        case .standard: "Steel anvil and spark on a steel-blue ground, with four swatches"
        case .light: "Anvil and spark on a light ground, with four swatches"
        case .dark: "Anvil and spark on near-black, with four swatches"
        case .mono: "Anvil, spark and swatches in one gray"
        case .nozzleDial: "A nozzle seen head-on inside a temperature dial"
        }
    }

    /// The icon's document name: `Gallery` for the primary icon, else the alternate's.
    var document: String {
        switch self {
        case .standard: "Gallery"
        case .light: "Gallery-Light"
        case .dark: "Gallery-Dark"
        case .mono: "Gallery-Mono"
        case .nozzleDial: "Gallery-NozzleDial"
        }
    }

    /// The alternate icon's name, nil for the primary icon.
    var alternateName: String? { self == .standard ? nil : document }

    /// The icon's picture: a 256 px render of the same layers, bundled beside the Settings code,
    /// since iOS doesn't hand an app its own icons as images.
    var preview: UIImage? { UIImage(named: "IconPreview-\(document)") }

    @MainActor static var current: AppIconChoice {
        let name = UIApplication.shared.alternateIconName
        return allCases.first { $0.alternateName == name } ?? .standard
    }
}

/// Settings › App Icon: a grid of the Gallery's icons, a check on the one in use.
struct AppIconSettings: View {
    @Binding var choice: AppIconChoice
    @State private var failure: String?
    @State private var pending: AppIconChoice?
    @ScaledMetric(relativeTo: .body) private var cardSide = 72.0

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: cardSide + Tokens.Spacing.l), spacing: Tokens.Spacing.l, alignment: .top)]
    }

    var body: some View {
        Form {
            Section {
                LazyVGrid(columns: columns, spacing: Tokens.Spacing.l) {
                    ForEach(AppIconChoice.allCases) { icon in
                        Button {
                            Task { await choose(icon) }
                        } label: {
                            IconCard(icon: icon, side: cardSide, isCurrent: icon == choice, isPending: icon == pending)
                        }
                        .buttonStyle(.plain)
                        .disabled(pending != nil)
                        .accessibilityIdentifier("settings.appIcon.\(icon.rawValue)")
                    }
                }
                .padding(.vertical, Tokens.Spacing.s)
            } footer: {
                if let failure {
                    Text("iOS didn't change the icon: \(failure)")
                } else {
                    Text("Built by forge's icon tool from Thingforge's anvil, with the Gallery's swatches so the two never look alike. iOS confirms a change with an alert of its own.")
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
                Text("Templates and Make Your Own try other grounds and swatches around the same anvil. iOS shows only icons built into the app, so a design becomes one as a row in forge's icon tool.")
            }
        }
        .navigationTitle("App Icon")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func choose(_ icon: AppIconChoice) async {
        guard UIApplication.shared.supportsAlternateIcons else {
            failure = String(localized: "this device doesn't support alternate icons.")
            return
        }
        guard UIApplication.shared.alternateIconName != icon.alternateName else {
            choice = icon
            return
        }
        pending = icon
        defer { pending = nil }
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
    let side: Double
    let isCurrent: Bool
    let isPending: Bool

    var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            AppIconImage(image: icon.preview, side: side)
                .overlay {
                    if isPending { ProgressView() }
                }
            Text(icon.name)
                .textRole(.caption)
                .font(.footnote)
                .multilineTextAlignment(.center)
            Image(systemName: isCurrent ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(HierarchicalShapeStyle.tertiary))
        }
        .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(icon.name))
        .accessibilityValue(Text(icon.summary))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

/// An icon picture as the home screen shows it: the squircle mask and a hairline edge.
struct AppIconImage: View {
    let image: UIImage?
    let side: Double

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().interpolation(.high).scaledToFill()
            } else {
                Rectangle().fill(.fill.secondary)
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: side * 0.225, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: side * 0.225, style: .continuous).strokeBorder(.separator, lineWidth: 0.5)
        }
        .accessibilityHidden(true)
    }
}
