// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import CaptureKit
import ForgeUI
import SwiftUI

/// Settings › Developer › Record Camera Frames (debug builds): records a few seconds of the
/// LiDAR camera's frames into *On My iPhone › Thingforge › Frame Recordings*, so CaptureKit's
/// fake engine can replay real parts (docs/plans/create-camera.md, E0; docs/features/create.md).
struct FrameRecorderView: View {
    @State private var camera = LiveCamera(goal: .part)
    @State private var recorder = ARFrameRecorder()
    @AppStorage("developer.frameRecorder.seconds") private var seconds = 10

    static var folder: URL { URL.documentsDirectory.appending(path: "Frame Recordings", directoryHint: .isDirectory) }

    var body: some View {
        ZStack(alignment: .bottom) {
            if camera.engine == .arKit, camera.access != .denied {
                CameraPreview(camera: camera)
                    .ignoresSafeArea()
            } else {
                ContentUnavailableView("Needs the LiDAR Camera", systemImage: "camera.metering.unknown",
                                       description: Text("Recording frames needs a device with LiDAR and camera access."))
            }
            controls
                .padding()
                .background(.regularMaterial, in: .rect(cornerRadius: 16))
                .padding()
        }
        .navigationTitle("Record Camera Frames")
        .navigationBarTitleDisplayMode(.inline)
        .task { await camera.start() }
        .onDisappear {
            recorder.finish()
            camera.stop()
        }
    }

    @ViewBuilder private var controls: some View {
        VStack(spacing: 12) {
            switch recorder.state {
            case .idle, .failed:
                if case .failed(let message) = recorder.state {
                    Text(message).foregroundStyle(.red).font(.footnote)
                }
                Picker("Length", selection: $seconds) {
                    Text("10 s").tag(10)
                    Text("30 s").tag(30)
                    Text("60 s").tag(60)
                }
                .pickerStyle(.segmented)
                Button("Record", systemImage: "record.circle", action: record)
                    .actionButton(.primary)
                    .disabled(!camera.isRunning || camera.engine != .arKit)
                Text("Move slowly round the part, ten frames a second. Images keep no location or device details.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            case .recording(let frames, let secondsLeft):
                Text("Recording: \(frames) frames, \(secondsLeft) s left")
                    .monospacedDigit()
                Button("Stop", systemImage: "stop.circle", action: recorder.finish)
                    .actionButton(.secondary)
            case .saving:
                ProgressView("Saving…")
            case .finished(let url, let frames):
                Text("Saved \(frames) frames to On My iPhone › Thingforge › Frame Recordings › \(url.lastPathComponent).")
                    .font(.footnote)
                HStack {
                    ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
                    Button("Record Again", systemImage: "record.circle", action: record)
                }
                .actionButton(.secondary)
            }
        }
        .frame(maxWidth: 480)
    }

    private func record() {
        guard let engine = camera.currentEngine as? ARCamera else { return }
        let name = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).timeSeparator(.omitted))
        recorder.record(engine, seconds: Double(seconds), into: Self.folder.appending(path: name, directoryHint: .isDirectory))
    }
}
#endif
