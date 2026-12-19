// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Stop Print, which asks first in a confirmation dialog anchored to it (UI-21, SWIFTUI-56): the
/// same for a tap, VoiceOver and Switch Control. The caller gives it its style: a bordered
/// button on the dashboard, glass over the camera.
struct StopPrintButton: View {
    /// The file and how far it got, for the dialog: "benchy.gcode at 42%".
    let job: String
    let stop: () -> Void
    @State private var confirming = false

    var body: some View {
        Button("Stop Print", systemImage: "stop.fill", role: .destructive) { confirming = true }
            .confirmationDialog("Stop the print?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Stop Print", role: .destructive, action: stop)
            } message: {
                Text("\(job). This can't be undone.")
            }
            .accessibilityIdentifier("printer.stop")
    }

    /// The dialog's words for a job: its file and percent.
    static func job(file: String?, progress: Double?) -> String {
        let name = file.map { ($0 as NSString).lastPathComponent } ?? String(localized: "The current file")
        let percent = (progress ?? 0).formatted(.percent.precision(.fractionLength(0)))
        return String(localized: "\(name) at \(percent)")
    }
}
