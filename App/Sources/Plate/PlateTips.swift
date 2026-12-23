// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import TipKit

/// What comes after the first slice, under Preview and Export. Opening either ends it.
struct FirstSliceTip: Tip {
    static let sliced = Tips.Event(id: "slice.finished")

    var id: String { "workspace.firstSlice" }
    var title: Text { Text("Your first slice") }
    var message: Text? { Text("Preview shows it layer by layer. Print checks the printer first; Export saves the G-code.") }
    var image: Image? { Image(systemName: "square.stack.3d.up") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.sliced) { $0.donations.count >= 1 }]
    }
}

/// How to move around the plate, over the canvas once a part is on it. Turning, zooming or
/// selecting ends it.
struct WorkspaceGesturesTip: Tip {
    static let opened = Tips.Event(id: "workspace.opened")

    var id: String { "workspace.gestures" }
    var title: Text { Text("Move around the plate") }
    var message: Text? { Text("Drag to turn, pinch to zoom, two fingers to pan. Tap an object, then drag to move it.") }
    var image: Image? { Image(systemName: "hand.draw") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.opened) { $0.donations.count >= 1 }]
    }
}
