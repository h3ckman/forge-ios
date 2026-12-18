// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import PrinterKit
@testable import Forge

@Suite("The Printer tab's cameras")
struct PrinterCameraTests {
    private let url = URL(string: "http://workshop.local/webcam/?action=snapshot")!

    @Test func onlyEnabledCamerasWithStills() {
        let cameras = PrinterCamera.all(in: [Webcam(name: "Bed", snapshotURL: url), Webcam(name: "Off", snapshotURL: url, isEnabled: false),
                                             Webcam(name: "Stream only", streamURL: url)])
        #expect(cameras.map(\.name) == ["Bed"])
    }

    @Test func mountsBecomeOneMirrorAndSomeTurns() {
        func camera(h: Bool = false, v: Bool = false, rotation: Int = 0) -> PrinterCamera? {
            PrinterCamera(Webcam(name: "C", snapshotURL: url, flipHorizontal: h, flipVertical: v, rotation: rotation))
        }
        #expect(camera(rotation: 90)?.quarterTurns == 1)
        #expect(camera(rotation: 90)?.flipped == false)
        #expect(camera(h: true, v: true)?.quarterTurns == 2, "both flips are a half turn")
        #expect(camera(h: true, v: true)?.flipped == false)
        #expect(camera(v: true)?.quarterTurns == 2)
        #expect(camera(v: true)?.flipped == true)
        #expect(camera(h: true, rotation: 90)?.quarterTurns == 3, "a mirror before the turn reverses it")
        #expect(camera(h: true, rotation: 90)?.flipped == true)
    }
}
