// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What the things in Settings › Licenses are, in the order the page shows them.
enum LicenseGroup: CaseIterable, Hashable {
    case thingforge, onDeviceAI, aiLibraries, slicing, orcaSlicerLibraries, prusaSlicerLibraries, library3D, fonts, rustLibraries

    var title: Text {
        switch self {
        case .thingforge: Text("Thingforge", comment: "Licenses: the app's own license")
        case .onDeviceAI: Text("On-Device AI")
        case .aiLibraries: Text("AI Libraries", comment: "Licenses: the libraries inside llama.cpp")
        case .slicing: Text("Slicing")
        case .orcaSlicerLibraries: Text("OrcaSlicer's Libraries", comment: "Licenses: the libraries inside the slicing engine")
        case .prusaSlicerLibraries: Text("PrusaSlicer's Libraries", comment: "Licenses: the libraries inside the PrusaSlicer engine")
        case .library3D: Text("3D Library")
        case .fonts: Text("Generator Fonts")
        case .rustLibraries: Text("Rust Libraries", comment: "Licenses: the libraries inside Sampo3D")
        }
    }

    /// The fonts' page says where they come from; the other groups' footers are on the first page.
    var pageFooter: Text? {
        self == .fonts
            ? Text("The fonts generators set letters in come from Google Fonts. Each keeps its own license, and none is sold on its own.")
            : nil
    }
}
