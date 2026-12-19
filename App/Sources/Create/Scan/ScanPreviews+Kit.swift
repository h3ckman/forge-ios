// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import SwiftUI

// Build Model (C2) on sample data: the review of a photo scan, on iPad, the built model with its
// choices, on its side, and at an accessibility size. Object Capture runs only on a device.

private struct BuildPreview: View {
    let session: ScanModelSession

    var body: some View {
        ScanBuildView(session: session, onUse: { _ in }, onClose: {}, onWalkAround: {}, onAddPhotos: { _ in })
            .environment(ProjectsStore.shared)
    }
}

#Preview("Build Model · review") { BuildPreview(session: .sampleStart(size: true)) }

#Preview("Build Model · review, iPad", traits: .fixedLayout(width: 1180, height: 820)) {
    BuildPreview(session: .sampleStart(size: true))
}

#Preview("Build Model · ready") { BuildPreview(session: .sample()) }

#Preview("Build Model · ready, on its side", traits: .landscapeLeft) { BuildPreview(session: .sample()) }

#Preview("Build Model · review, AX5") { BuildPreview(session: .sampleStart()).dynamicTypeSize(.accessibility5) }
#endif
