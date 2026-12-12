// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A model's licence, normalized so every source answers the same questions: may I sell
/// prints, may I remix it, whom do I credit (forge D-23, D-33).
public struct CatalogLicense: Hashable, Codable, Sendable {
    /// An SPDX identifier where one exists (`CC-BY-4.0`, `CC0-1.0`), `LicenseRef-<name>` for a
    /// site's own licence (`LicenseRef-MyMiniFactory`), `public-domain` for works without
    /// copyright, or `unknown`.
    public var id: String
    /// The name to show, as the source gives it.
    public var name: String
    public var url: URL?
    /// Conditions beyond the licence itself, such as NASA's media guidelines.
    public var terms: String?
    /// What the source says directly, when it gives permissions rather than (or as well as) a
    /// licence name; these win over what the id implies.
    public var commercial: Bool?
    public var derivatives: Bool?

    public init(id: String, name: String, url: URL? = nil, terms: String? = nil, commercial: Bool? = nil, derivatives: Bool? = nil) {
        self.id = id
        self.name = name
        self.url = url
        self.terms = terms
        self.commercial = commercial
        self.derivatives = derivatives
    }

    public static let unknown = CatalogLicense(id: "unknown", name: "Licence unknown")

    private var parts: Set<String> { Set(id.uppercased().split(separator: "-").map(String.init)) }
    private var isCreativeCommons: Bool { id.uppercased().hasPrefix("CC-") }

    public var isPublicDomain: Bool { id == "public-domain" || id.uppercased() == "CC0-1.0" || id.uppercased() == "CC-PDDC" }
    public var isKnown: Bool { id != "unknown" }
    /// A site's own licence: its id names the site, not the permissions, so only `commercial`
    /// and `derivatives` grant anything.
    public var isSiteLicence: Bool { id.hasPrefix("LicenseRef-") }

    /// Prints may be sold. Unknown licences say no: ask the creator.
    public var allowsCommercialUse: Bool {
        if let commercial { return commercial }
        guard isKnown, !isSiteLicence else { return false }
        return !(isCreativeCommons && parts.contains("NC")) && !id.uppercased().contains("NONCOMMERCIAL")
    }

    /// Remixes are allowed: opening it in Design, scaling it into something new (D-33).
    public var allowsDerivatives: Bool {
        if let derivatives { return derivatives }
        guard isKnown, !isSiteLicence else { return false }
        return !(isCreativeCommons && parts.contains("ND"))
    }

    public var requiresAttribution: Bool { isCreativeCommons && parts.contains("BY") || id.uppercased().hasPrefix("GPL") }
    public var isShareAlike: Bool { isCreativeCommons && parts.contains("SA") || id.uppercased().hasPrefix("GPL") }

    /// Reads the licence strings sites use ("Creative Commons - Attribution - Non-Commercial",
    /// "cc-by-nc-sa", "Public Domain") into SPDX ids. Anything it can't read is `unknown`,
    /// keeping the site's text as the name. An id that is already a `LicenseRef-` stays as it is.
    public static func normalized(_ text: String, url: URL? = nil) -> CatalogLicense {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasPrefix("LicenseRef-"), !raw.contains(where: \.isWhitespace) { return CatalogLicense(id: raw, name: raw, url: url) }
        let lower = raw.lowercased()
        let words = Set(lower.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        let version = lower.range(of: #"\d\.\d"#, options: .regularExpression).map { String(lower[$0]) }

        if words.contains("cc0") || lower.contains("cc zero") { return CatalogLicense(id: "CC0-1.0", name: "CC0 1.0", url: url) }
        if lower.contains("public domain") || words.contains("pd") || words.contains("pddc") {
            return CatalogLicense(id: "public-domain", name: "Public domain", url: url)
        }
        if lower.contains("creative commons") || words.contains("cc") || lower.hasPrefix("cc-") || lower.hasPrefix("cc ") {
            var flags = ["BY"]
            if words.contains("nc") || lower.contains("non-commercial") || lower.contains("noncommercial") || lower.contains("non commercial") { flags.append("NC") }
            if words.contains("nd") || lower.contains("no derivative") || lower.contains("noderivative") || lower.contains("no-derivative") { flags.append("ND") }
            else if words.contains("sa") || lower.contains("share alike") || lower.contains("sharealike") || lower.contains("share-alike") { flags.append("SA") }
            let v = version ?? "4.0"
            return CatalogLicense(id: "CC-\(flags.joined(separator: "-"))-\(v)", name: "CC \(flags.joined(separator: "-")) \(v)", url: url)
        }
        if words.contains("lgpl") { return CatalogLicense(id: "LGPL-\(version ?? "3.0")", name: raw, url: url) }
        if words.contains("gpl") || lower.contains("gnu general public") { return CatalogLicense(id: "GPL-\(version ?? "3.0")", name: raw, url: url) }
        if words.contains("mit") { return CatalogLicense(id: "MIT", name: "MIT", url: url) }
        if words.contains("bsd") { return CatalogLicense(id: "BSD", name: raw, url: url) }
        return CatalogLicense(id: "unknown", name: raw.isEmpty ? CatalogLicense.unknown.name : raw, url: url)
    }
}
