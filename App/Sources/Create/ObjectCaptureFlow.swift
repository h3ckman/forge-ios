// SPDX-License-Identifier: AGPL-3.0-only
import RealityKit
import SwiftUI

/// A guided walk-around capture with Apple's Object Capture (forge D-08, `scanning.md`):
/// Apple's view does the guidance; Forge adds the start, pass, and finish controls. Images and
/// the checkpoint go into the capture's own folders; reconstruction happens later (on the
/// device at `.reduced`, or on the Mac at `.raw`, D-19).
struct ObjectCaptureFlow: View {
    let images: URL
    let checkpoint: URL
    /// `true` when images were captured, `false` when cancelled or failed.
    let onDone: (Bool) -> Void

    @State private var session: ObjectCaptureSession?
    @State private var state: ObjectCaptureSession.CaptureState = .initializing
    @State private var passComplete = false
    /// Object Capture's camera has frames to show. Until then its view is black, so the
    /// flow says what's happening instead of offering Continue.
    @State private var cameraIsUp = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let session {
                ObjectCaptureView(session: session)
                    .ignoresSafeArea()
            }
            if !cameraIsUp, !isFailed {
                ProgressView("Starting the camera…")
                    .padding()
                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
            }
            VStack {
                HStack {
                    Button("Cancel", systemImage: "xmark") {
                        session?.cancel()
                        onDone(false)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .controlSize(.large)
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
        case .capturing:
            if passComplete {
                VStack(spacing: 12) {
                    Text("Pass complete. Flip the object to capture its underside, or finish.")
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .glassEffect(.regular, in: .rect(cornerRadius: 16))
                    HStack {
                        Button("Flip it", systemImage: "arrow.triangle.2.circlepath") {
                            passComplete = false
                            session?.beginNewScanPassAfterFlip()
                        }
                        .buttonStyle(.glass)
                        Button("Another pass", systemImage: "arrow.up.and.down") {
                            passComplete = false
                            session?.beginNewScanPass()
                        }
                        .buttonStyle(.glass)
                        primary("Finish", systemImage: "checkmark") { session?.finish() }
                    }
                }
            } else {
                Button("Finish early", systemImage: "checkmark") { session?.finish() }
                    .buttonStyle(.glass)
            }
        case .finishing:
            ProgressView("Saving images…")
                .padding()
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        case .failed(let error):
            VStack(spacing: 12) {
                Text("Object Capture stopped. \(ObjectCaptureFlow.message(for: error))")
                    .multilineTextAlignment(.center)
                primary("Close", systemImage: "xmark") { onDone(false) }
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
            for await done in session.userCompletedScanPassUpdates { passComplete = done }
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
                onDone(true)
                return
            }
        }
    }
}
