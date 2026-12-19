// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import SwiftUI

/// Build Model's review before building (create-camera plan E7): the stage (the cameras placed
/// around the object, once the poses pass has run), and the checklist under it on a phone or
/// beside it on a wide window or a phone on its side (`ScanReviewLayout`'s rule): the kit's
/// `CoverageRing` (thin sides dashed, never color alone), the headline and advice, the LiDAR
/// size, Build Model (filled), Another Pass or Scan the Bottom, and Add Photos (held: Photos,
/// Files). Every prompt is a suggestion; building is never blocked.
struct ScanReviewPageView: View {
    @Bindable var session: ScanModelSession
    let onDevice: Bool
    let onBuild: () -> Void
    let onAskMac: () -> Void
    let onNext: (ScanReview.Next) -> Void
    let onAddPhotos: ((ScanReview.PhotoSource) -> Void)?
    @ScaledMetric(relativeTo: .headline) private var ringSize = 88
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScanReviewLayout {
            stage
        } panel: {
            panel
        }
        .task { await session.reviewAppeared() }
    }

    // MARK: The stage

    @ViewBuilder private var stage: some View {
        ZStack(alignment: .top) {
            if !session.cameras.isEmpty {
                PlacedCamerasView(cameras: session.cameras, center: session.camerasCenter)
                    .padding(Tokens.Spacing.xl)
            } else if session.isCheckingCoverage {
                ProgressView { Text("Placing the cameras…", tableName: "Create", comment: "Build Model: the poses pass is running") }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: session.source == .photos ? "photo.stack" : "rotate.3d")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
            InstructionCapsule(session.cameras.isEmpty
                               ? Text("^[\(session.imageCount) photo](inflect: true)", tableName: "Create", comment: "Build Model: how many photos")
                               : Text("^[\(session.cameras.count) photo](inflect: true), placed where they were taken", tableName: "Create",
                                      comment: "Build Model: the photos placed around the object"),
                               systemImage: "camera")
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.top, Tokens.Spacing.m)
        }
    }

    // MARK: The checklist

    private var review: ScanReview { session.review }

    private var panel: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            let ring = coverageRing.frame(width: min(ringSize, 120), height: min(ringSize, 120))
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    ring
                    summary
                }
            } else {
                HStack(alignment: .top, spacing: Tokens.Spacing.m) {
                    ring
                    summary
                    Spacer(minLength: 0)
                }
            }
            Button(action: onDevice ? onBuild : onAskMac) {
                primaryTitle
            }
            .actionButton(.primary, fillsWidth: true)
            .disabled(!onDevice && session.macRequested)
            .accessibilityIdentifier("create.scan.build-model")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Spacing.s) { secondaryActions }.fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Tokens.Spacing.s) { secondaryActions }
            }
            ForEach(notes, id: \.self) { note in
                Text(verbatim: note).font(.footnote).foregroundStyle(.secondary)
            }
            Text(onDevice
                 ? "Building a model takes a few minutes, on this device."
                 : "This device can’t build models. Thingforge’s Mac helper builds it at full detail once the project syncs.",
                 tableName: "Create", comment: "Build Model: where the model is built")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    /// The eight sides clockwise from the front, then the top; thin sides are dashed.
    private var coverageRing: some View {
        let sides = PhotoCoverage.Side.allCases.filter { $0 != .top }
        let thin = sides.filter { review.fill($0) < 1 }
        return ForgeUI.CoverageRing(sides: sides.map { review.fill($0) }, top: review.fill(.top), thinBelow: 1,
                            summary: !review.isChecked
                                ? Text("Not checked yet", tableName: "Create", comment: "Build Model: coverage before the check")
                                : thin.isEmpty
                                    ? Text("Every side covered", tableName: "Create", comment: "Build Model: coverage, all sides")
                                    : Text("Thin: \(thin.map { String(localized: CoverageText.resource($0)) }.formatted(.list(type: .and)))",
                                           tableName: "Create", comment: "Build Model: the thin sides"))
            .opacity(review.isChecked ? 1 : 0.5)
    }

    private var primaryTitle: Text {
        if onDevice { return Text("Build Model", tableName: "Create", comment: "Build Model: builds on this device") }
        return session.macRequested
            ? Text("Mac Asked to Build It", tableName: "Create", comment: "Build Model: the Mac was asked")
            : Text("Ask My Mac to Build It", tableName: "Create", comment: "Build Model: asks the Mac")
    }

    @ViewBuilder private var summary: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Label {
                Text(review.headline).font(.headline)
            } icon: {
                if review.prompts.isEmpty && review.isChecked {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Tokens.Color.Status.success)
                }
            }
            .labelStyle(.titleAndIcon)
            if session.isCheckingCoverage {
                ProgressView { Text("Placing the cameras…", tableName: "Create", comment: "Build Model: the poses pass is running").font(.subheadline) }
            } else if !review.details.isEmpty {
                Text(verbatim: review.detailText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let size = review.size {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Tokens.Spacing.s) { sizeLine(size) }
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) { sizeLine(size) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func sizeLine(_ size: ScanReview.Size) -> some View {
        Text(verbatim: ScanReview.sizeText(size))
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
        Label(ScanReview.sizeSource(size), systemImage: "camera.metering.matrix")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder private var secondaryActions: some View {
        if let next = review.next {
            Button { onNext(next) } label: {
                (next == .scanTheBottom
                    ? Text("Scan the Bottom", tableName: "Create", comment: "Build Model: another pass with the object turned over")
                    : Text("Another Pass", tableName: "Create", comment: "Build Model: more photos all round"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .actionButton(.secondary)
        }
        if let onAddPhotos {
            Button { onAddPhotos(.camera) } label: {
                Text("Add Photos", tableName: "Create", comment: "Build Model: back to the camera for photos")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .actionButton(.secondary)
            .contextMenu {
                Button { onAddPhotos(.camera) } label: {
                    Label { Text("Take Photos", tableName: "Create", comment: "Build Model: photos with the camera") } icon: { Image(systemName: "camera") }
                }
                Button { onAddPhotos(.library) } label: {
                    Label { Text("From Photos", tableName: "Create", comment: "Build Model: photos from the library") } icon: {
                        Image(systemName: "photo.on.rectangle")
                    }
                }
                Button { onAddPhotos(.files) } label: {
                    Label { Text("From Files", tableName: "Create", comment: "Build Model: photos from Files") } icon: { Image(systemName: "folder") }
                }
            }
            .accessibilityHint(Text("Takes more photos. Hold for Photos or Files.", tableName: "Create", comment: "Build Model: Add Photos' hint"))
            .accessibilityIdentifier("create.scan.add-photos")
        }
    }

    private var notes: [String] {
        var notes: [String] = []
        if case .tooFew(let missing) = PhotoRecommendation.level(for: session.imageCount) {
            notes.append(String(localized: "^[\(missing) more photo](inflect: true) would help a first try: Apple suggests 20 to 200, each overlapping its neighbors.",
                                table: "Create", comment: "Build Model: too few photos"))
        }
        if session.capture.importedPhotos > 0 {
            notes.append(String(localized: "Added photos work only if they’re all of this one object, taken all round it.",
                                table: "Create", comment: "Build Model: imported photos"))
        }
        if session.exceedsDeviceImageLimit, let limit = Reconstruction.maximumImageCount {
            notes.append(String(localized: "This device builds from up to \(limit) photos; the rest are left out. Your Mac uses them all.",
                                table: "Create", comment: "Build Model: the device's photo limit"))
        }
        if let note = session.coverageNote { notes.append(note) }
        if !onDevice, session.coverage == nil {
            notes.append(String(localized: "This device can’t place the cameras; the Mac checks when it builds.",
                                table: "Create", comment: "Build Model: no poses pass here"))
        }
        return notes
    }
}
