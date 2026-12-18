// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A settings row's label, as the Gallery's Settings scene draws it: a full-color tile (UI-36),
/// the title, and the line under it that explains the row (UI-25).
struct SettingsTileLabel: View {
    let title: Text
    var line: Text?
    let systemImage: String
    let color: Color

    init(_ title: LocalizedStringResource, line: LocalizedStringResource? = nil, systemImage: String, color: Color) {
        self.init(title: Text(title), line: line.map { Text($0) }, systemImage: systemImage, color: color)
    }

    init(title: Text, line: Text?, systemImage: String, color: Color) {
        self.title = title
        self.line = line
        self.systemImage = systemImage
        self.color = color
    }

    var body: some View {
        Label {
            title
            if let line { line }
        } icon: {
            IconTile(systemImage: systemImage, color: color, size: .small)
        }
    }
}
