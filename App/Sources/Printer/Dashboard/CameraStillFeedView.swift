// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// A printer camera's still, fetched again about once a second while `isActive` (snapshots,
/// not a stream). It hands its content the latest picture, the camera's state and how old the
/// picture is; a failed fetch keeps the last picture until it's stale.
struct CameraStillFeedView<Content: View>: View {
    let camera: PrinterCamera
    var isActive = true
    @ViewBuilder let content: (_ picture: Image?, _ state: CameraState, _ age: Text?) -> Content

    @State private var picture: UIImage?
    @State private var takenAt: Date?
    @State private var failed = false
    /// The tick the fetch in flight started at, so the next tick doesn't cancel it.
    @State private var fetching: Date?

    /// A picture older than this, with the camera not answering, counts as offline.
    private static var staleAfter: TimeInterval { 10 }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            content(picture.map(Image.init(uiImage:)), state(at: timeline.date), age(at: timeline.date))
                .task(id: Tick(camera: camera, date: fetching ?? timeline.date, isActive: isActive)) {
                    guard isActive, fetching == nil else { return }
                    fetching = timeline.date
                    defer { fetching = nil }
                    await fetch()
                }
        }
    }

    private struct Tick: Equatable {
        let camera: PrinterCamera
        let date: Date
        let isActive: Bool
    }

    private func fetch() async {
        do {
            let image = try await Self.image(from: camera.snapshotURL)
            picture = image
            takenAt = .now
            failed = false
        } catch is CancellationError {
            return
        } catch {
            failed = true
        }
    }

    private func state(at date: Date) -> CameraState {
        guard let takenAt else { return failed ? .offline : .connecting }
        return failed && date.timeIntervalSince(takenAt) > Self.staleAfter ? .offline : .snapshots
    }

    /// "Now", then "3s", "1m 5s".
    private func age(at date: Date) -> Text? {
        guard let takenAt else { return nil }
        let seconds = Int(date.timeIntervalSince(takenAt))
        guard seconds >= 2 else { return Text("Now") }
        return Text(Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .narrow)))
    }

    /// Fetches and decodes the still off the main actor (SWIFT-3).
    @concurrent private nonisolated static func image(from url: URL) async throws -> UIImage {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        let (data, _) = try await URLSession.shared.data(for: request)
        try Task.checkCancellation()
        guard let image = UIImage(data: data) else { throw URLError(.cannotDecodeContentData) }
        return image
    }
}
