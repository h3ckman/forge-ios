// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The Color vision switch: how the Gallery looks to someone with a color vision deficiency,
/// simulated over the whole window so every color pairing can be judged (rule 42).
enum ColorVision: String, CaseIterable, Identifiable, Sendable {
    case none, grayscale, protanopia, deuteranopia, tritanopia
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .none: "None"
        case .grayscale: "Grayscale"
        case .protanopia: "Protanopia"
        case .deuteranopia: "Deuteranopia"
        case .tritanopia: "Tritanopia"
        }
    }

    /// What it is, for the sheet.
    var note: LocalizedStringResource {
        switch self {
        case .none: "Colors as they are"
        case .grayscale: "Luminance only"
        case .protanopia: "No red cones"
        case .deuteranopia: "No green cones"
        case .tritanopia: "No blue cones"
        }
    }

    /// The 3×3 matrix applied to red, green and blue, row by row. The dichromacies are Machado,
    /// Oliveira and Fernandes (2009) at full severity; grayscale is Rec. 709 luminance.
    var matrix: [Float] {
        switch self {
        case .none: [1, 0, 0, 0, 1, 0, 0, 0, 1]
        case .grayscale: [0.2126, 0.7152, 0.0722, 0.2126, 0.7152, 0.0722, 0.2126, 0.7152, 0.0722]
        case .protanopia: [0.152286, 1.052583, -0.204868, 0.114503, 0.786281, 0.099216, -0.003882, -0.048116, 1.051998]
        case .deuteranopia: [0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413, -0.011820, 0.042940, 0.968881]
        case .tritanopia: [1.255528, -0.076749, -0.178779, -0.078411, 0.930809, 0.147602, 0.004733, 0.691367, 0.303900]
        }
    }
}

extension View {
    /// Draws this view as `vision` sees it. The matrix goes through SwiftUI's color matrix
    /// filter, the one behind `grayscale(_:)` and `hueRotation(_:)`, because that's a
    /// Core Animation filter that reaches UIKit-backed views (lists, bars, text fields) too. A
    /// Metal `colorEffect` over the window draws those as yellow placeholders. The filter works
    /// on encoded sRGB, so it approximates the linear-RGB model, which is close enough to judge
    /// pairings by. None is the identity matrix, so switching keeps every page's state.
    func colorVision(_ vision: ColorVision) -> some View {
        _colorMatrix(vision.colorMatrix)
    }
}

private extension ColorVision {
    var colorMatrix: _ColorMatrix {
        let m = matrix
        var result = _ColorMatrix()
        (result.m11, result.m12, result.m13) = (m[0], m[1], m[2])
        (result.m21, result.m22, result.m23) = (m[3], m[4], m[5])
        (result.m31, result.m32, result.m33) = (m[6], m[7], m[8])
        return result
    }
}
