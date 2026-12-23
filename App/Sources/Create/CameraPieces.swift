// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import SwiftUI
import UIKit

// The pieces of the camera page: what shows without a camera, the reticle, the shutter,
// the side buttons and the one hint.

/// Shown where the camera would be: in the Simulator, on a device without a camera, when
/// camera access is off, and while the camera starts (behind the permission alert, and
/// under the preview until it fades in). Describing, typing measurements, and importing
/// still work.
struct CameraPlaceholder: View {
    enum Reason { case noCamera, denied, starting }
    let reason: Reason
    /// A phone on its side: just the title.
    var isCompactHeight = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.16), Color(white: 0.06)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if reason == .starting {
                // Only the camera's place, nothing to read: it's gone in a moment.
                Color.clear
                    .accessibilityElement()
                    .accessibilityLabel("Starting the camera")
            } else {
                message
            }
        }
    }

    private var message: some View {
        VStack(spacing: 10) {
            if !isCompactHeight {
                Image(systemName: reason == .denied ? "video.slash" : "camera")
                    .font(.system(size: 40, weight: .light))
                    .accessibilityHidden(true)
            }
            Text(reason == .denied ? "Camera access is off" : "No camera here")
                .font(.headline)
            if !isCompactHeight {
                Text(reason == .denied
                     ? "Turn on camera access in Settings to photograph and measure. You can still describe the part or type its measurements."
                     : "Describe the part or type its measurements. Photos, measuring, and Object Capture use the camera on iPhone and iPad.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
            }
            if reason == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Open Settings", destination: url)
                    .buttonStyle(.glass)
            }
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding()
        .padding(.top, isCompactHeight ? 140 : 0)
        .padding(.bottom, isCompactHeight ? 0 : 160)
        .accessibilityElement(children: .combine)
    }
}

/// The crosshair in the middle of the view while measuring, as in Apple's Measure.
struct Reticle: View {
    var body: some View {
        ZStack {
            Circle().stroke(.white, lineWidth: 2).frame(width: 28, height: 28)
            Circle().fill(.white).frame(width: 4, height: 4)
        }
        .shadow(radius: 2)
        .accessibilityHidden(true)
    }
}
