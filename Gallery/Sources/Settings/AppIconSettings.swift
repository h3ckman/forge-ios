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
        case .standard: "Four blocks in steel, bronze, cream and ember on graphite"
        case .light: "Four blocks in steel, bronze, graphite and ember on a light ground"
        case .dark: "Four blocks on near-black, the ember one glowing"
        case .mono: "Four blocks in one gray, the last one brightest"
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

/// Settings › App Icon: iOS's own inline `Picker`, one row per icon with its picture, so the
/// check, the selection and VoiceOver's "Selected" are the system's. Choosing one asks iOS to
/// change the icon; the row shows a spinner until it has.
struct AppIconSettings: View {
    @Binding var choice: AppIconChoice
    @State private var failure: String?
    @State private var pending: AppIconChoice?
    @ScaledMetric(relativeTo: .body) private var iconSide = 60.0

    private enum Route: Hashable { case templates, maker }

    var body: some View {
        Form {
            Section {
                Picker(selection: Binding(get: { pending ?? choice }, set: { icon in Task { await choose(icon) } })) {
                    ForEach(AppIconChoice.allCases) { icon in
                        IconRow(icon: icon, side: iconSide, isPending: icon == pending)
                            .tag(icon)
                            .accessibilityIdentifier("settings.appIcon.\(icon.rawValue)")
                    }
                } label: {
                    Text("App Icon")
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .disabled(pending != nil)
            } footer: {
                if let failure {
                    Text("iOS didn't change the icon: \(failure)")
                } else {
                    Text("Built by forge's icon tool: the kit's blocks in Thingforge's steel, bronze and ember. iOS confirms a change with an alert of its own.")
                }
            }

            Section {
                NavigationLink(value: Route.templates) {
                    Label("Templates", systemImage: "square.grid.3x3.square")
                }
                .accessibilityIdentifier("settings.appIcon.templates")
                NavigationLink(value: Route.maker) {
                    Label("Make Your Own", systemImage: "paintpalette")
                }
                .accessibilityIdentifier("settings.appIcon.maker")
            } header: {
                Text("More Icons")
            } footer: {
                Text("Templates and Make Your Own try other grounds and block colors. iOS shows only icons built into the app, so a design becomes one as a row in forge's icon tool.")
            }
        }
        .navigationDestination(for: Route.self) { route in
            switch route {
            case .templates: IconTemplatesPage()
            case .maker: IconMakerPage()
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

/// One icon's row in the picker: its picture, its name and what it shows. The picker draws
/// the check.
private struct IconRow: View {
    let icon: AppIconChoice
    let side: Double
    let isPending: Bool

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(icon.name)
                Text(icon.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            AppIconImage(image: icon.preview, side: side)
                .overlay {
                    if isPending { ProgressView() }
                }
        }
        .labelStyle(.titleAndIcon)
        .padding(.vertical, Tokens.Spacing.xxs)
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
