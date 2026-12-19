// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Opens a help page over the current screen, like `openURL`: `openHelp(.printers)`.
/// `helpSheet()` sets it at the root of each presentation.
struct OpenHelpAction {
    var open: @MainActor (HelpTopic) -> Void = { _ in }

    @MainActor func callAsFunction(_ topic: HelpTopic) { open(topic) }
}

extension EnvironmentValues {
    @Entry var openHelp = OpenHelpAction()
}

extension View {
    /// Presents the help page `openHelp` asks for, as a sheet over this view. Set at the app's
    /// root and at the root of full-screen covers, which a sheet from the root can't cover.
    func helpSheet() -> some View {
        modifier(HelpSheet())
    }
}

private struct HelpSheet: ViewModifier {
    @State private var page: HelpPage?
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false

    func body(content: Content) -> some View {
        content
            .environment(\.openHelp, OpenHelpAction { page = HelpPage($0) })
            .sheet(item: $page) { page in
                if rebuilt {
                    // Apple Support's article reader: a large sheet, its X trailing (UI-16).
                    NavigationStack {
                        HelpArticleView(page)
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button(role: .close) { self.page = nil }
                                        .accessibilityIdentifier("help.close")
                                }
                            }
                    }
                } else {
                    NavigationStack {
                        HelpView(page)
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) { Button("Done") { self.page = nil } }
                            }
                    }
                }
            }
    }
}
