// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

extension IdentityColor {
    /// A small filled circle in this color for a menu picker's value. A menu draws its value's
    /// symbol in the menu's tint, so the dot is an image that keeps its own color, as the Gallery's
    /// Add Printer scene draws it.
    var menuDot: UIImage {
        let symbol = UIImage(systemName: "circle.fill", withConfiguration: UIImage.SymbolConfiguration(textStyle: .caption1))
        return symbol?.withTintColor(UIColor(color), renderingMode: .alwaysOriginal) ?? UIImage()
    }
}
