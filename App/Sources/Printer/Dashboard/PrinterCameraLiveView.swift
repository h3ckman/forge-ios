// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// One printer camera full screen, as Home's camera viewer: X leading, the camera's name as the
/// title with a menu of the printer's other cameras, the printer under it, and the picture
/// letterboxed on black, pinch to zoom. The print's readings sit at the top and its controls on
/// glass at the bottom (UI-33, 48). Stills refresh about once a second.
struct PrinterCameraLiveView: View {
    let store: PrinterStore
    let cameras: [PrinterCamera]
    let printerName: String
    @State private var cameraID: PrinterCamera.ID
    @State private var scale = 1.0
    @State private var offset = CGSize.zero
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayUnits) private var units
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.printerClockNow) private var fixedNow
    @Environment(\.timeZone) private var timeZone
    @Environment(\.forgeMotion) private var motion

    init(store: PrinterStore, cameras: [PrinterCamera], startingAt camera: PrinterCamera, printerName: String) {
        self.store = store
        self.cameras = cameras.contains(camera) ? cameras : [camera] + cameras
        self.printerName = printerName
        _cameraID = State(initialValue: camera.id)
    }

    private var camera: PrinterCamera { cameras.first { $0.id == cameraID } ?? cameras[0] }

    var body: some View {
        NavigationStack {
            CameraStillFeedView(camera: camera) { picture, state, _ in
                ZStack {
                    Color.black
                        .overlay {
                            if let picture {
                                picture
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .zoomableMedia(scale: $scale, offset: $offset, quarterTurns: camera.quarterTurns,
                                                   flipped: camera.flipped)
                                    .accessibilityLabel(Text("Latest picture from \(camera.name)"))
                            }
                        }
                        .clipped()
                        .ignoresSafeArea()
                        .overlay {
                            if !state.showsPicture { CameraStateMessage(state) }
                        }
                    // The edges darken under the bars and controls (the overlay study's camera treatment).
                    VStack(spacing: 0) {
                        MediaScrim(.top, strength: 0.5).frame(height: Tokens.Size.hitTarget * 3)
                        Spacer(minLength: 0)
                        MediaScrim(.bottom).frame(height: Tokens.Size.hitTarget * 4)
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    VStack(spacing: 0) {
                        if let readout {
                            PrintStatusOverlay(readout).contentTransition(.numericText())
                        }
                        Spacer(minLength: 0)
                    }
                }
                .accessibilityIdentifier("printer.live.picture")
            }
            .safeAreaInset(edge: .bottom) {
                if store.hasJob, store.can(.jobControlling) { controls.padding() }
            }
            .background(Color.black)
            .navigationTitle(camera.name)
            .navigationSubtitle(printerName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarTitleMenu {
                if cameras.count > 1 {
                    Picker("Camera", selection: $cameraID) {
                        ForEach(cameras) { camera in
                            Label(camera.name, systemImage: CameraSource.thisPrinter.systemImage).tag(camera.id)
                        }
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier("printer.live.close")
                }
                ToolbarItemGroup(placement: .secondaryAction) {
                    Button("Actual Size", systemImage: "arrow.down.right.and.arrow.up.left") {
                        withAnimation(motion.resolveMovement(.forge())) { scale = 1; offset = .zero }
                    }
                    .disabled(scale <= 1.01)
                }
            }
            .onChange(of: cameraID) {
                scale = 1
                offset = .zero
            }
        }
        .environment(\.colorScheme, .dark)
    }

    /// The print's readings, while there's a print.
    private var readout: PrintReadout? {
        guard store.hasJob, let job = store.snapshot.job else { return nil }
        let status = PrinterDashboardStatus(store: store, printerName: printerName, now: fixedNow ?? .now, timeZone: timeZone)
        let nozzle = store.snapshot.heater(role: .nozzle(0))?.actual
        let bed = store.snapshot.heater(role: .bed)?.actual
        return PrintReadout(title: Text(status.title), progress: store.progress ?? 0,
                            layer: Text(status.layer ?? "–"),
                            nozzle: Text(nozzle.map(units.temperature) ?? "–"),
                            bed: Text(bed.map(units.temperature) ?? "–"),
                            timeLeft: Text(status.timeLeft ?? "–"),
                            state: job.state == .paused ? Text("Paused") : nil,
                            isPaused: job.state == .paused)
    }

    /// Pause or Resume and Stop Print on glass; they stack at the accessibility sizes.
    private var controls: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.s))
        return GlassEffectContainer(spacing: Tokens.Spacing.s) {
            layout {
                if store.isPaused {
                    Button("Resume", systemImage: "play.fill") { Task { await store.resume() } }
                        .accessibilityIdentifier("printer.live.resume")
                } else {
                    Button("Pause", systemImage: "pause.fill") { Task { await store.pause() } }
                        .accessibilityIdentifier("printer.live.pause")
                }
                StopPrintButton(job: StopPrintButton.job(file: store.snapshot.job?.file, progress: store.progress)) {
                    Task { await store.cancel() }
                }
            }
            .buttonStyle(.glass)
            .disabled(store.link != .connected)
        }
    }
}
