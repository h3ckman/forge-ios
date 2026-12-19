// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension EnvironmentValues {
    /// The root's namespace for the plate's zoom: a view that opens the plate marks itself with
    /// `.zoomSource(id:in:)` here and names the same id in `WorkspaceSession.zoomSource`.
    @Entry var plateZoom: Namespace.ID?
}
