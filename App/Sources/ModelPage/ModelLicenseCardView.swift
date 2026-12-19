// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// The license in plain words (D-23, D-33): its name and what it allows in a line, a link to
/// its text, then what a person may do with prints, each as a symbol and a word.
struct ModelLicenseCardView: View {
    let license: CatalogLicense

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text("License", tableName: "Discover", comment: "Model page: the license card's header")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            GroupBox {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    if let url = license.url {
                        Link(destination: url) {
                            HStack(spacing: Tokens.Spacing.s) {
                                name
                                Spacer(minLength: 0)
                                Image(systemName: "arrow.up.forward").foregroundStyle(.tertiary).accessibilityHidden(true)
                            }
                            .contentShape(.rect)
                        }
                        .foregroundStyle(.primary)
                        .accessibilityHint(Text("Opens the license in Safari.", tableName: "Discover", comment: "Model page: the license link's hint"))
                    } else {
                        name
                    }
                    permission(String(localized: "Sell Prints", table: "Discover", comment: "Model page: license row"),
                               allowed: license.allowsCommercialUse)
                    permission(String(localized: "Remix and Change It", table: "Discover", comment: "Model page: license row"),
                               allowed: license.allowsDerivatives)
                    LabeledContent(String(localized: "Credit the Creator", table: "Discover", comment: "Model page: license row"),
                                   value: license.requiresAttribution
                                       ? String(localized: "Required", table: "Discover", comment: "Model page: Credit the Creator's value")
                                       : String(localized: "Not Required", table: "Discover", comment: "Model page: Credit the Creator's value"))
                    if license.isShareAlike {
                        Text("Remixes must use the same license.", tableName: "Discover", comment: "Model page: share-alike licenses")
                            .font(.footnote)
                    }
                }
            }
            .groupBoxStyle(.card())
            if let terms = license.terms {
                Text(terms)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("model.license")
    }

    private var name: some View {
        IconTileRow(Text(license.isPublicDomain ? String(localized: "Public Domain", table: "Discover", comment: "Model page: a license's name")
                         : license.name),
                    subtitle: Text(summary),
                    systemImage: license.isPublicDomain ? "checkmark.seal" : "c.circle", color: .gray)
    }

    private func permission(_ title: String, allowed: Bool) -> some View {
        LabeledContent(title) {
            Label {
                Text(allowed ? String(localized: "Yes", table: "Discover", comment: "Model page: a license permission")
                     : String(localized: "No", table: "Discover", comment: "Model page: a license permission"))
            } icon: {
                Image(systemName: allowed ? "checkmark" : "xmark")
            }
            .labelStyle(.titleAndIcon)
            .foregroundStyle(allowed ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        }
    }

    /// What the license allows, in a line.
    private var summary: String {
        if license.isPublicDomain {
            return String(localized: "No conditions: print, change and sell it", table: "Discover", comment: "Model page: a license in a line")
        }
        if !license.isKnown {
            return String(localized: "Ask the creator before you share or sell prints", table: "Discover", comment: "Model page: a license in a line")
        }
        let credit = license.requiresAttribution
        switch (license.allowsDerivatives, license.allowsCommercialUse) {
        case (true, true):
            return credit ? String(localized: "Print, remix and sell it, with credit", table: "Discover", comment: "Model page: a license in a line")
                : String(localized: "Print, remix and sell it", table: "Discover", comment: "Model page: a license in a line")
        case (true, false):
            return credit ? String(localized: "Print and remix it, with credit, but not for sale", table: "Discover", comment: "Model page: a license in a line")
                : String(localized: "Print and remix it, but not for sale", table: "Discover", comment: "Model page: a license in a line")
        case (false, true):
            return credit ? String(localized: "Print and sell it as it is, with credit", table: "Discover", comment: "Model page: a license in a line")
                : String(localized: "Print and sell it as it is", table: "Discover", comment: "Model page: a license in a line")
        case (false, false):
            return credit ? String(localized: "Print it as it is, with credit, but not for sale", table: "Discover", comment: "Model page: a license in a line")
                : String(localized: "Print it as it is, but not for sale", table: "Discover", comment: "Model page: a license in a line")
        }
    }
}
