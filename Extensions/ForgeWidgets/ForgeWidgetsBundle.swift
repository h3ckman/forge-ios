// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import WidgetKit
import LiveActivityShared

/// Forge's widget extension. Today it carries the print Live Activity; its views and
/// previews live in LiveActivityShared, beside the attributes the app starts it with.
@main
struct ForgeWidgetsBundle: WidgetBundle {
    var body: some Widget {
        PrintActivityWidget()
    }
}
