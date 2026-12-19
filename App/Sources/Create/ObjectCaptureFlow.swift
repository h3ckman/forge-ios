// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import RealityKit
import SwiftUI

/// A guided walk-around capture with Apple's Object Capture (forge D-08, `scanning.md`):
/// Apple's view does the guidance; Forge adds the start and finish controls, and at the end of
/// each pass the review (create-camera plan E7): the point cloud so far, the checklist, and
/// Make a Model, Scan the Bottom (or Another Pass) and Add Photos. Images and the checkpoint go
/// into the capture's own folders; reconstruction happens later (on the device at `.reduced`,
/// or on the Mac at `.raw`, D-19).
struct ObjectCaptureFlow: View {
    let images: URL
    let checkpoint: URL
    /// The object's LiDAR size, when the capture has one.
    var size: ScanReview.Size?
    let onDone: (Outcome) -> Void

    enum Outcome: Equatable {
        case cancelled
        /// Images were captured; what the person chose next.
        case captured(ScanReview.WalkAround, then: Then)
    }

    enum Then: Equatable {
        /// Make a Model from the review: build straight away.
        case makeModel
        /// Finished early, before a pass was done: the review in Make a model, without building.
        case review
        case addPhotos(ScanReview.PhotoSource)
    }

    @State private var session: ObjectCaptureSession?
    @State private var state: ObjectCaptureSession.CaptureState = .initializing
    @State private var passComplete = false
    @State private var walkAround = ScanReview.WalkAround(passes: 0)
    /// The pass under way began after turning the object over.
    @State private var passIsFlipped = false
    @State private var then: Then = .makeModel
    /// Object Capture's camera has frames to show. Until then its view is black, so the
    /// flow says what's happening instead of offering Continue.
    @State private var cameraIsUp = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let session {
                if isReviewing {
                    review(session)
                } else {
                    ObjectCaptureView(session: session)
                        .ignoresSafeArea()
                }
            }
            if !cameraIsUp, !isFailed {
                ProgressView("Starting the camera…")
                    .padding()
                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
            }
            VStack {
                HStack {
                    if OverhaulSwitch.rebuilt.isOn {
                        Button(role: .close) {
                            session?.cancel()
                            onDone(.cancelled)
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                    } else {
                        Button("Cancel", systemImage: "xmark") {
                            session?.cancel()
                            onDone(.cancelled)
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .controlSize(.large)
                    }
                    Spacer()
                }
                Spacer()
                controls
            }
            .padding()
        }
        .task { await run() }
    }

    private var isFailed: Bool {
        if case .failed = state { return true }
        return false
    }

    @ViewBuilder private var controls: some View {
        switch state {
        case .ready where !cameraIsUp:
            EmptyView()
        case .ready:
            primary("Continue", systemImage: "viewfinder") { _ = session?.startDetecting() }
        case .detecting:
            HStack {
                Button("Reset", systemImage: "arrow.counterclockwise") { _ = session?.resetDetection() }
                    .buttonStyle(.glass)
                primary("Start capture", systemImage: "camera.aperture") { session?.startCapturing() }
            }
        case .capturing where passComplete:
            EmptyView()
        case .capturing:
            Button("Finish early", systemImage: "checkmark") { finish(then: .review) }
                .buttonStyle(.glass)
        case .finishing:
            ProgressView("Saving images…")
                .padding()
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        case .failed(let error):
            VStack(spacing: 12) {
                Text("Object Capture stopped. \(ObjectCaptureFlow.message(for: error))")
                    .multilineTextAlignment(.center)
                primary("Close", systemImage: "xmark") { onDone(.cancelled) }
            }
            .padding()
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
        default:
            EmptyView()
        }
    }

    /// Plain words for why Object Capture stopped; never the framework's domain or code.
    static func message(for error: any Error) -> String {
        guard let error = error as? ObjectCaptureSession.Error else {
            return String(localized: "Try again, or take photos all round the object instead.")
        }
        switch error {
        case .trackingFailed:
            return String(localized: "It lost track of the object. Move more slowly, keep the object in view, and try again in brighter, even light.")
        case .insufficientStorage:
            return String(localized: "There isn’t enough free space on this device. Free up some space and try again.")
        default:
            return String(localized: "Try again, or take photos all round the object instead.")
        }
    }

    private var isReviewing: Bool { state == .capturing && passComplete }

    /// The review at the end of a pass: the point cloud on the stage (Apple's view turns with a
    /// drag), the checklist beside or under it.
    private func review(_ session: ObjectCaptureSession) -> some View {
        ScanReviewLayout {
            ZStack(alignment: .bottom) {
                ObjectCapturePointCloudView(session: session)
                    .showShotLocations()
                ScanReviewCaption(text: Text("Drag to turn · ^[\(session.numberOfShotsTaken) photo](inflect: true)"),
                                  systemImage: "rotate.3d")
                    .padding(.bottom, 16)
            }
        } panel: {
            ScanReviewPanel(
                review: ScanReview(capture: .walkAround(currentWalkAround, live: true), size: size),
                footer: Reconstruction.isSupported
                    ? "Making a model takes a few minutes, on this device."
                    : "This device can’t build models. Thingforge’s Mac helper builds it at full detail once the project syncs.",
                onMakeModel: { finish(then: .makeModel) },
                onNext: { next in
                    passComplete = false
                    passIsFlipped = next == .scanTheBottom
                    if passIsFlipped { session.beginNewScanPassAfterFlip() } else { session.beginNewScanPass() }
                },
                onAddPhotos: { finish(then: .addPhotos($0)) })
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private var currentWalkAround: ScanReview.WalkAround {
        var walk = walkAround
        walk.photos = session?.numberOfShotsTaken ?? walk.photos
        return walk
    }

    private func finish(then next: Then) {
        then = next
        walkAround = currentWalkAround
        session?.finish()
    }

    private func primary(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: systemImage, action: action)
            .buttonStyle(.glassProminent)
            .controlSize(.large)
    }

    private func run() async {
        let session = ObjectCaptureSession()
        var configuration = ObjectCaptureSession.Configuration()
        configuration.checkpointDirectory = checkpoint
        configuration.isOverCaptureEnabled = true
        session.start(imagesDirectory: images, configuration: configuration)
        self.session = session
        Task {
            for await done in session.userCompletedScanPassUpdates {
                if done, !passComplete {
                    walkAround.passes += 1
                    if passIsFlipped { walkAround.bottomSeen = true }
                }
                passComplete = done
            }
        }
        Task {
            // `Tracking` isn't Sendable, so its update stream can't be read here; the property
            // is read on the main actor instead. Continue appears after 12 s regardless, so
            // the flow can't stall.
            let start = ContinuousClock.now
            while !cameraIsUp {
                switch session.cameraTracking {
                case .notAvailable, .limited(reason: .initializing):
                    if ContinuousClock.now - start > .seconds(12) { cameraIsUp = true }
                default:
                    cameraIsUp = true
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        for await newState in session.stateUpdates {
            state = newState
            if case .completed = newState {
                onDone(.captured(walkAround, then: then))
                return
            }
        }
    }
}
