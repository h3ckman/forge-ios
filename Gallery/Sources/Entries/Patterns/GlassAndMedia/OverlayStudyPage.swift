// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The overlay study (forge `00-phase-0.md`, "The overlay study"; Phase 0b item 6): each overlay
/// treatment over the five backdrops, in Light and Dark and with Increase Contrast, and the
/// treatment recommended for the camera, the plate and photos. Reduce Transparency is a device
/// setting with no trait or environment value an app can set, so the study shows it when the
/// device has it on. Foundations › Glass links here.
struct OverlayStudyPage: View {
    @Environment(\.sampleConditions) private var conditions
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var deviceReducesTransparency
    @State private var condition = StudyCondition.all
    @State private var only: OverlayTreatment?
    @State private var paused = false

    private var context: EntryContext {
        GlassMediaPatternEntries.overlayStudy.context(variant: GlassMediaPatternEntries.overlayStudy.defaultVariant,
                                                      state: .full, conditions: conditions)
    }

    private var readout: PrintReadout { context.glassMediaReadout(paused: paused) }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                introduction
                recommendation
                Picker("Conditions", selection: $condition) {
                    ForEach(StudyCondition.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                ForEach(only.map { [$0] } ?? OverlayTreatment.allCases) { treatment in
                    treatmentSection(treatment)
                }
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: 1200)
            .frame(maxWidth: .infinity)
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle("Overlay Study")
        .pageControls("Overlay Study") {
            Picker("Conditions", selection: $condition) {
                ForEach(StudyCondition.allCases) { Text($0.name).tag($0) }
            }
            Picker("Treatment", selection: $only) {
                Text("All").tag(OverlayTreatment?.none)
                ForEach(OverlayTreatment.allCases) { Text($0.name).tag(Optional($0)) }
            }
            Toggle("Paused print", isOn: $paused)
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text("Words and marks over pictures we don't control: the printer's camera, the 3D plate and photos. Each treatment carries the same print status over the five backdrops. Controls are glass in every one (rule 33); what changes is how the readings sit beside them.")
                .font(.body)
            Text("Light and Dark are set in SwiftUI's environment and Increase Contrast on a hosting controller's traits, so iOS draws glass, materials and colors as it would with each on. Reduce Transparency can only be set on the device, in Settings › Accessibility › Display & Text Size; turn it on and every cell here shows it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Label(deviceReducesTransparency ? "Reduce Transparency is on: every cell shows it." : "Reduce Transparency is off on this device.",
                  systemImage: "circle.lefthalf.filled")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var recommendation: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            Text("Recommended").font(.title2.bold())
            Text("Alex confirms at checkpoint 0b.").font(.subheadline).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Tokens.Spacing.l) { recommendationCards }
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) { recommendationCards }
            }
        }
    }

    @ViewBuilder private var recommendationCards: some View {
        ForEach(OverlayMedia.allCases) { media in
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                OverlayStudyCell(treatment: media.recommended, backdrop: media.studyBackdrop, readout: readout)
                    .environment(\.colorScheme, media == .camera ? .dark : colorScheme)
                    .overlayStudyCellFrame()
                Label { Text(media.name) } icon: { Image(systemName: media.systemImage) }
                    .font(.headline)
                Label { Text(media.recommended.name) } icon: { Image(systemName: media.recommended.systemImage) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
                ForEach(media.reasons.indices, id: \.self) { index in
                    Text(media.reasons[index]).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: OverlayStudyCell.width, alignment: .leading)
        }
    }

    private func treatmentSection(_ treatment: OverlayTreatment) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Label { Text(treatment.name) } icon: { Image(systemName: treatment.systemImage) }
                .font(.title3.bold())
            Text(treatment.studyNote).font(.subheadline).foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.m, verticalSpacing: Tokens.Spacing.m) {
                    GridRow {
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        ForEach(StudyBackdrop.allCases) { backdrop in
                            Text(backdrop.name).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(condition.shown) { shown in
                        GridRow {
                            Text(shown.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: Tokens.Size.hitTarget * 2, alignment: .leading)
                            ForEach(StudyBackdrop.allCases) { backdrop in
                                shown.apply(OverlayStudyCell(treatment: treatment, backdrop: backdrop, readout: readout),
                                            scheme: colorScheme)
                                    .overlayStudyCellFrame()
                            }
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }
}

/// One treatment over one backdrop: the print's status in the treatment at the top, a
/// reticle for the outlined treatment, and the controls (glass, always) with a Live mark at the
/// bottom.
struct OverlayStudyCell: View {
    let treatment: OverlayTreatment
    let backdrop: StudyBackdrop
    let readout: PrintReadout

    static let width = Tokens.Size.inspectorWidth

    var body: some View {
        Backdrop(backdrop.kind)
            .overlay(alignment: .top) { PrintStatusOverlay(readout, treatment: treatment) }
            .overlay {
                if treatment == .outlinedReticles {
                    Reticle(.corners)
                        .frame(width: Self.width * 0.3, height: Self.width * 0.3)
                        .offset(y: Tokens.Spacing.xl)
                }
            }
            .overlay(alignment: .bottom) {
                HStack(spacing: Tokens.Spacing.s) {
                    LiveMark()
                    Spacer(minLength: 0)
                    // The camera's buttons keep their size, as iOS's own bars do (SWIFTUI-84).
                    Group {
                        Button {} label: { Label("Switch Camera", systemImage: "arrow.triangle.2.circlepath.camera") }
                        Button {} label: { Label("Snapshot", systemImage: "camera") }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityShowsLargeContentViewer()
                }
                .padding(Tokens.Spacing.s)
                .background(alignment: .bottom) {
                    if treatment == .scrims { MediaScrim(.bottom).padding(.top, -Tokens.Spacing.l) }
                }
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("\(treatment.name) over \(backdrop.name)"))
    }
}

extension View {
    /// A study cell's size: a 4:3 picture as wide as an inspector, taller as the text grows, so
    /// the readout and the camera's buttons never overlap.
    func overlayStudyCellFrame() -> some View {
        modifier(OverlayStudyCellFrame())
    }
}

private struct OverlayStudyCellFrame: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var height = OverlayStudyCell.width * 0.75

    func body(content: Content) -> some View {
        content.frame(width: OverlayStudyCell.width, height: height)
    }
}

/// The conditions a treatment is judged in.
enum StudyCondition: String, CaseIterable, Identifiable {
    case all, light, dark, increaseContrast
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .all: "All"
        case .light: "Light"
        case .dark: "Dark"
        case .increaseContrast: "Increase Contrast"
        }
    }

    /// The rows a choice shows.
    var shown: [StudyCondition] { self == .all ? [.light, .dark, .increaseContrast] : [self] }

    /// Draws `cell` in this condition; Increase Contrast keeps the page's appearance.
    @MainActor @ViewBuilder func apply(_ cell: OverlayStudyCell, scheme: ColorScheme) -> some View {
        switch self {
        case .light: cell.environment(\.colorScheme, .light)
        case .dark: cell.environment(\.colorScheme, .dark)
        case .increaseContrast, .all: TraitHost(dark: scheme == .dark, increasedContrast: true) { cell }
        }
    }
}

/// Hosts a view under trait overrides SwiftUI's environment can't set: Increase Contrast is a
/// trait (`accessibilityContrast`), so iOS's glass, materials and colors draw it as they would
/// with the setting on.
struct TraitHost<Content: View>: UIViewControllerRepresentable {
    let dark: Bool
    let increasedContrast: Bool
    @ViewBuilder let content: Content

    func makeUIViewController(context: Context) -> UIHostingController<Content> {
        let host = UIHostingController(rootView: content)
        host.view.backgroundColor = .clear
        apply(to: host)
        return host
    }

    func updateUIViewController(_ host: UIHostingController<Content>, context: Context) {
        host.rootView = content
        apply(to: host)
    }

    private func apply(to host: UIHostingController<Content>) {
        host.traitOverrides.userInterfaceStyle = dark ? .dark : .light
        host.traitOverrides.accessibilityContrast = increasedContrast ? .high : .normal
    }
}

extension OverlayMedia {
    /// The study backdrop each kind of picture is judged on first.
    var studyBackdrop: StudyBackdrop {
        switch self {
        case .camera: .camera
        case .plate: .plate
        case .photo: .bright
        }
    }

    /// Why the study recommends its treatment, for the page and the entry's About.
    var reasons: [LocalizedStringResource] {
        switch self {
        case .camera:
            ["A printer's camera is always dark, and its brightest spot, the enclosure's light, sits along the top edge, right where the top scrim is darkest.",
             "Scrims leave the middle of the picture, where the part is, untouched.",
             "A gradient isn't a transparency effect: Reduce Transparency leaves it as it is, and Increase Contrast deepens it.",
             "States (Live, Paused) go in solid capsules, marks are outlined, and the controls stay glass."]
        case .plate:
            ["The plate is our own canvas: quiet, even, and in Light and Dark, so glass reads over it as it does over a page.",
             "Everything over it is a control or reads beside one (tools, modes, the scrubber, a handle's readout): the control layer, glass by rule 33.",
             "iOS frosts the glass for Reduce Transparency and edges it for Increase Contrast on its own.",
             "Marks on parts, the selection and the turning ring, are outlined."]
        case .photo:
            ["Photos are bright, busy and someone else's: white words on a scrim can't reach 4.5:1 over a bright sky without darkening a third of the picture.",
             "A material blurs whatever is behind it, follows Light and Dark, and iOS makes it opaque with Reduce Transparency.",
             "Keep the panel compact, at an edge; a vibrant label is for one line on it."]
        }
    }
}

extension OverlayTreatment {
    /// Where the treatment holds up and where to watch it.
    var studyNote: LocalizedStringResource {
        switch self {
        case .glassControls:
            "Holds up over the plate and quiet pictures, in both appearances. Watch it over the busy texture and the camera's light, where glass takes on what's behind it."
        case .materialPanels:
            "The most reliable for words over photos, in Light and Dark. It hides the most of the picture, so keep it compact and at an edge."
        case .scrims:
            "Best on dark pictures and the camera; the middle stays clear. Over the bright photo the top of the scrim is too light for small text."
        case .vibrantLabels:
            "Elegant on photos in Dark. The thinnest material lets the busy texture through, so keep it to one short line."
        case .solidCapsules:
            "Reads over anything, with or without Reduce Transparency. Heavy as a block of readings; best for one state, such as Live or Failed."
        case .outlinedReticles:
            "For marks, not words: frames and targets stay clear over bright and dark. Words with only a halo break up over the busy texture."
        }
    }
}

#Preview("Overlay study") {
    NavigationStack { OverlayStudyPage() }
}
