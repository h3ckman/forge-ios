// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// Hero art for the glass and media entries: the Gallery's drawn photo with a model's symbol on
/// it, at a 4:3 frame that takes the width it's given.
struct GlassHeroArt: View {
    let systemImage: String
    var backdrop: BackdropKind = .photo

    var body: some View {
        Backdrop(backdrop)
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay {
                Image(systemName: systemImage)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: Tokens.Spacing.m, y: Tokens.Spacing.xs)
                    .padding(Tokens.Spacing.xxxl)
                    .padding(.horizontal, Tokens.Spacing.xxxl)
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// The Gallery's drawn photos as real images: rendered once from `Backdrop`, kept in memory, and
/// written to a temporary file so `AsyncImage` can load one from a `file:` URL with no network.
@MainActor
enum GlassSamplePhoto {
    private static var images: [BackdropKind: UIImage] = [:]

    static func image(_ kind: BackdropKind) -> UIImage? {
        if let image = images[kind] { return image }
        let renderer = ImageRenderer(content: GlassHeroArt(systemImage: "sailboat.fill", backdrop: kind)
            .frame(width: 640, height: 480))
        renderer.scale = 2
        guard let image = renderer.uiImage else { return nil }
        images[kind] = image
        return image
    }

    /// A `file:` URL to the photo, written on first use.
    static func fileURL(_ kind: BackdropKind) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "gallery-sample-\(kind.rawValue).png")
        if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) { return url }
        guard let data = image(kind)?.pngData() else { return nil }
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// A `file:` URL that never exists, for the failure phase.
    static var missingURL: URL { URL.temporaryDirectory.appending(path: "gallery-sample-missing.png") }
}

/// The sample print the Glance entries show: tower.3mf on the Ender, 42 %, 1 h 12 min left.
struct GlanceSamplePrint {
    enum Phase: String, CaseIterable {
        case printing = "Printing", paused = "Paused", done = "Done", failed = "Failed"

        var systemImage: String {
            switch self {
            case .printing: "printer.fill"
            case .paused: "pause.circle.fill"
            case .done: "checkmark.circle.fill"
            case .failed: "exclamationmark.triangle.fill"
            }
        }

        var color: AdaptiveColor {
            switch self {
            case .printing: Tokens.Color.Printer.printing
            case .paused: Tokens.Color.Printer.paused
            case .done: Tokens.Color.Printer.done
            case .failed: Tokens.Color.Printer.error
            }
        }
    }

    let printer: Samples.Printer
    let phase: Phase
    let progress: Double

    init(context: EntryContext) {
        printer = Samples.printers[0]
        phase = Phase(rawValue: context.choice("phase")) ?? .printing
        let percent = context.count("progress")
        progress = phase == .done ? 1 : Double(percent) / 100
    }

    var job: String { printer.job ?? "tower.3mf" }
    var percentText: String { progress.formatted(.percent.precision(.fractionLength(0))) }

    var minutesLeft: Int {
        guard phase == .printing || phase == .paused else { return 0 }
        let total = Double(printer.minutesLeft ?? 72) / max(0.01, 1 - printer.progress)
        return Int((total * (1 - progress)).rounded())
    }

    var timeLeftText: String {
        switch phase {
        case .done: return "Finished"
        case .failed: return "Stopped at \(percentText)"
        case .printing, .paused:
            let duration = Duration.seconds(minutesLeft * 60)
            return "\(duration.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))) left"
        }
    }

    var shortTimeLeft: String {
        let duration = Duration.seconds(minutesLeft * 60)
        return duration.formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    var nozzleText: String { "\(printer.nozzle) °C" }
}

/// `ProgressView(value:)` drawn as the Glance drawings' ring: a track and an arc in the tint, at
/// any size. The system's `.circular` style keeps its own size, so it can't stand in for the
/// island's mark or StandBy's ring at theirs. VoiceOver reads it as the system's progress view.
struct GlanceRingProgressViewStyle: ProgressViewStyle {
    var lineWidth: CGFloat = Tokens.Spacing.xs

    func makeBody(configuration: Configuration) -> some View {
        let fraction = configuration.fractionCompleted ?? 0
        return ZStack {
            Circle().stroke(.tint.opacity(0.25), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(.tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityRepresentation {
            ProgressView(value: fraction).progressViewStyle(.linear)
        }
    }
}

extension ProgressViewStyle where Self == GlanceRingProgressViewStyle {
    static func glanceRing(lineWidth: CGFloat = Tokens.Spacing.xs) -> Self { Self(lineWidth: lineWidth) }
}

extension View {
    /// Words over a photo or the camera on a dark scrim capsule, which reads over any picture, as
    /// Camera's zoom stops sit in dark circles (rule 33). Darker with Reduce Transparency or
    /// Increase Contrast.
    func mediaScrim() -> some View {
        modifier(ScrimCapsule())
    }
}

private struct ScrimCapsule: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let solid = reduceTransparency || contrast == .increased
        content
            .background(.black.opacity(solid ? StyleMetrics.scrimOpacityHigh : StyleMetrics.scrimOpacity), in: .capsule)
            .environment(\.colorScheme, .dark)
    }
}
