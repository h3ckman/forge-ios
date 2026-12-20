// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Sampo3DGeometry
import SwiftUI

/// One finding from the geometry core, as a row under the setting it's about: an error in red
/// (Make waits for it), a warning in the warning color (Make still goes).
struct GeneratorFindingRowView: View {
    let finding: GeneratorFinding
    var field: GeneratorField?
    @Environment(\.displayUnits) private var units

    var body: some View {
        Label {
            Text(verbatim: GeneratorFindingMessage.text(for: finding, field: field, units: units))
        } icon: {
            Image(systemName: finding.isError ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill")
        }
        .font(.footnote)
        .foregroundStyle(finding.isError ? Tokens.Color.Status.critical : Tokens.Color.Status.warning)
        .accessibilityIdentifier("create.generator.finding")
    }
}
