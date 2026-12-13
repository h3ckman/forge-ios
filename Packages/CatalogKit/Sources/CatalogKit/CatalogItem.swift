// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Where catalogue items come from: Thingforge's own lists, the person's own, or a site.
public struct CatalogSourceID: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { rawValue = value }
    public var description: String { rawValue }

    /// The curated list in forge `catalog/featured.json`.
    public static let featured: CatalogSourceID = "featured"
    /// Thingforge Originals: simple shapes and, later, templates.
    public static let originals: CatalogSourceID = "originals"
    /// What the person saved from any source.
    public static let saved: CatalogSourceID = "saved"
    /// Recent projects and imports on this device.
    public static let recent: CatalogSourceID = "recent"

    public init(from decoder: any Decoder) throws { rawValue = try decoder.singleValueContainer().decode(String.self) }
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// A source as people see it: its name on every card and result, and what it asks us to show.
public struct CatalogSource: Hashable, Codable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        /// Picked by Thingforge (Featured).
        case curated
        /// Made by Thingforge (Originals).
        case original
        /// The person's own (Saved, Recent); never leaves the device.
        case personal
        /// Another site through its official API (D-33).
        case site
    }

    public var id: CatalogSourceID
    public var name: String
    public var kind: Kind
    public var homepage: URL?
    /// What the site's terms ask apps to show beside its content, such as "Powered by …".
    public var attribution: String?

    public init(id: CatalogSourceID, name: String, kind: Kind, homepage: URL? = nil, attribution: String? = nil) {
        self.id = id
        self.name = name
        self.kind = kind
        self.homepage = homepage
        self.attribution = attribution
    }
}

/// One model in the catalogue, the same shape whatever the source (forge D-33): who made it,
/// under what licence, where it lives, and how to get it. Its JSON is forge's shared catalogue
/// item (`spec/catalog-item.schema.json`, D-29), so bundled lists, caches, saved items and any
/// served catalogue use one shape on every platform; `CatalogItem+Coding.swift` maps the names.
public struct CatalogItem: Identifiable, Hashable, Codable, Sendable {
    /// Unique across sources: the source plus the source's own key.
    public struct ID: Hashable, Codable, Sendable, CustomStringConvertible {
        public var source: CatalogSourceID
        public var key: String
        public init(source: CatalogSourceID, key: String) {
            self.source = source
            self.key = key
        }
        public var description: String { "\(source):\(key)" }
    }

    /// How the person gets the model, from what the item carries.
    public enum Access: Hashable, Sendable {
        /// Files Thingforge can download straight from the source.
        case download
        /// A shape Thingforge builds on the device (Originals).
        case build
        /// Only a page to open in the browser (sites without file downloads).
        case link
    }

    public var id: ID
    public var title: String
    public var summary: String?
    /// How to print and put it together, in the maker's words; separate from the summary.
    public var instructions: String?
    public var creator: CatalogCreator?
    public var license: CatalogLicense
    public var images: [CatalogImage]
    public var files: [CatalogFile]
    /// Other things worth opening: build instructions, the original page's parts.
    public var links: [CatalogLink]
    /// The item's page at its source.
    public var pageURL: URL?
    /// The whole model's size in millimeters when known; files carry their own.
    public var dimensions: Dimensions?
    public var tags: [String]
    /// Ids from the shared vocabulary (`CatalogCategory`), so every source browses alike.
    public var categories: [String]
    /// Printing notes, from whoever listed it.
    public var notes: [String]
    /// Whether whoever listed it printed it and the notes come from that print.
    public var testPrinted: Bool
    /// A material family whoever listed it suggests: PLA, PETG, ABS, ASA, TPU, resin.
    public var material: String?
    /// The nozzle diameter they suggest, in millimeters.
    public var nozzle: Double?
    /// How long one print of every part takes, in minutes, from whoever listed it.
    public var printMinutes: Double?
    /// Filament for every part, in grams.
    public var filamentGrams: Double?
    /// The printer it was test-printed on.
    public var testPrinter: String?
    /// How many pieces to print and put together.
    public var parts: Int?
    /// Recommended values by SlicerKit common-setting id (`layer_height`, `infill_density`,
    /// `supports`…), in SlicerKit's units. Advice only: the person's profile decides, and ids
    /// the app doesn't know are ignored.
    public var printSettings: [String: CatalogSettingValue]
    /// When the model was made, when the source says.
    public var created: Date?
    public var published: Date?
    /// When the source last changed the model or its files.
    public var modified: Date?
    /// What a remix was made from, when known.
    public var basedOn: [CatalogReference]
    /// For Originals: the shape and its parameters.
    public var shape: ShapeRecipe?
    /// For Originals that are a generator preset (forge D-61): the generator and values that made
    /// the files, so Customise can open it. The files work without it.
    public var generator: CatalogGenerator?
    public var metrics: CatalogMetrics?
    /// What the content policy and the UI need to know about it.
    public var flags: Set<Flag>
    /// Source-specific values a provider wants to carry along, as text.
    public var extras: [String: String]

    public enum Flag: String, Codable, Sendable, Hashable {
        /// The site marks it adult or mature (forge `docs/content-policy.md`).
        case adult
        /// Sold, not free: shown as a link to the site, never downloaded.
        case paid
        /// A remix of another model.
        case remix
        /// The files carry their own supports, so the slicer needn't add them.
        case presupported
        /// The source says it was made with AI; shown as a label.
        case aiGenerated = "ai-generated"
        /// The source's own staff picked it.
        case staffPick = "staff-pick"
    }

    public init(
        id: ID, title: String, summary: String? = nil, instructions: String? = nil, creator: CatalogCreator? = nil, license: CatalogLicense,
        images: [CatalogImage] = [], files: [CatalogFile] = [], links: [CatalogLink] = [], pageURL: URL? = nil,
        dimensions: Dimensions? = nil, tags: [String] = [], categories: [String] = [], notes: [String] = [],
        testPrinted: Bool = false, material: String? = nil, nozzle: Double? = nil,
        printMinutes: Double? = nil, filamentGrams: Double? = nil, testPrinter: String? = nil, parts: Int? = nil,
        printSettings: [String: CatalogSettingValue] = [:], created: Date? = nil, published: Date? = nil,
        modified: Date? = nil, basedOn: [CatalogReference] = [], shape: ShapeRecipe? = nil, generator: CatalogGenerator? = nil,
        metrics: CatalogMetrics? = nil, flags: Set<Flag> = [], extras: [String: String] = [:]
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.instructions = instructions
        self.creator = creator
        self.license = license
        self.images = images
        self.files = files
        self.links = links
        self.pageURL = pageURL
        self.dimensions = dimensions
        self.tags = tags
        self.categories = categories
        self.notes = notes
        self.testPrinted = testPrinted
        self.material = material
        self.nozzle = nozzle
        self.printMinutes = printMinutes
        self.filamentGrams = filamentGrams
        self.testPrinter = testPrinter
        self.parts = parts
        self.printSettings = printSettings
        self.created = created
        self.published = published
        self.modified = modified
        self.basedOn = basedOn
        self.shape = shape
        self.generator = generator
        self.metrics = metrics
        self.flags = flags
        self.extras = extras
    }

    public var source: CatalogSourceID { id.source }

    public var access: Access {
        if shape != nil { return .build }
        if !files.isEmpty && !flags.contains(.paid) { return .download }
        return .link
    }

    /// The size to judge fit by: the item's own, else its shape's at the defaults, else its
    /// largest file's.
    public var printSize: Dimensions? {
        dimensions ?? shape.map { $0.dimensions($0.defaults) } ?? files.compactMap(\.dimensions).max { $0.volume < $1.volume }
    }
}

public struct CatalogCreator: Hashable, Codable, Sendable {
    public var name: String
    public var url: URL?
    /// Their picture at the source, for the credit line.
    public var image: URL?
    public init(name: String, url: URL? = nil, image: URL? = nil) {
        self.name = name
        self.url = url
        self.image = image
    }
}

/// What a remix was made from: the parent's page, or its catalogue id.
public enum CatalogReference: Hashable, Sendable {
    case page(URL)
    case item(CatalogItem.ID)
}

/// A recommended slicer value: a number, a choice, or a switch.
/// Which generator made an Original, and with what values (forge `spec/catalog-item.schema.json`
/// `generator`); values left out keep the generator's defaults.
public struct CatalogGenerator: Hashable, Codable, Sendable {
    public var id: String
    /// The generator version the prebuilt files match.
    public var version: Int?
    public var values: [String: CatalogSettingValue]

    public init(id: String, version: Int? = nil, values: [String: CatalogSettingValue] = [:]) {
        self.id = id
        self.version = version
        self.values = values
    }
}

public enum CatalogSettingValue: Hashable, Sendable {
    case number(Double)
    case text(String)
    case flag(Bool)
}

public struct CatalogImage: Hashable, Codable, Sendable {
    public var url: URL
    /// A smaller rendition for cards, when the source has one.
    public var thumbnail: URL?
    public init(url: URL, thumbnail: URL? = nil) {
        self.url = url
        self.thumbnail = thumbnail
    }
}

public struct CatalogLink: Hashable, Codable, Sendable {
    public var title: String
    public var url: URL
    public init(title: String, url: URL) {
        self.title = title
        self.url = url
    }
}

/// A printable file at the source. Only its description is ever cached; the bytes go straight
/// from the source to the person's projects.
public struct CatalogFile: Hashable, Codable, Sendable, Identifiable {
    public var name: String
    /// Where to fetch it. A provider whose links expire or need the person's sign-in resolves
    /// the real request in `CatalogProvider.download(_:of:)`.
    public var url: URL
    /// The file's extension, lowercased: stl, 3mf, obj, step, gcode.
    public var format: String
    public var bytes: Int?
    /// The unit the file's numbers are in; STL has none, so the source says.
    public var units: LengthUnit
    /// The model's size in millimeters, after `units`.
    public var dimensions: Dimensions?
    /// A render of this file, when the source has one.
    public var thumbnail: URL?
    /// When this file was uploaded or last replaced.
    public var modified: Date?
    /// How often this file was downloaded, as the source counts.
    public var downloads: Int?
    /// The hash a download must match.
    public var checksum: CatalogChecksum?

    public var id: URL { url }

    /// A zip archive: its printable files are unpacked after the download.
    public var isArchive: Bool { format == "zip" }

    public init(name: String, url: URL, format: String? = nil, bytes: Int? = nil, units: LengthUnit = .millimeters, dimensions: Dimensions? = nil,
                thumbnail: URL? = nil, modified: Date? = nil, downloads: Int? = nil, checksum: CatalogChecksum? = nil) {
        self.name = name
        self.url = url
        self.format = (format ?? url.pathExtension).lowercased()
        self.bytes = bytes
        self.units = units
        self.dimensions = dimensions
        self.thumbnail = thumbnail
        self.modified = modified
        self.downloads = downloads
        self.checksum = checksum
    }
}

/// A file's hash, written `algorithm:hex` so nobody has to guess the algorithm (forge
/// `spec/catalog-item.md` › File checksums by source).
public struct CatalogChecksum: Hashable, Sendable, Codable, CustomStringConvertible {
    public enum Algorithm: String, Sendable, CaseIterable {
        case md5, sha1, sha256, sha512
        /// Hex digits in a hash of this kind.
        public var length: Int {
            switch self {
            case .md5: 32
            case .sha1: 40
            case .sha256: 64
            case .sha512: 128
            }
        }
    }

    public var algorithm: Algorithm
    /// Lowercase hex.
    public var hex: String

    public init?(algorithm: Algorithm, hex: String) {
        let lower = hex.lowercased()
        guard lower.count == algorithm.length, lower.allSatisfy(\.isHexDigit) else { return nil }
        self.algorithm = algorithm
        self.hex = lower
    }

    /// Reads `md5:…`; nil for anything else.
    public init?(_ text: String) {
        let parts = text.split(separator: ":", maxSplits: 1)
        guard parts.count == 2, let algorithm = Algorithm(rawValue: parts[0].lowercased()) else { return nil }
        self.init(algorithm: algorithm, hex: String(parts[1]))
    }

    public var description: String { "\(algorithm.rawValue):\(hex)" }

    public init(from decoder: any Decoder) throws {
        let single = try decoder.singleValueContainer()
        let text = try single.decode(String.self)
        guard let value = CatalogChecksum(text) else {
            throw DecodingError.dataCorruptedError(in: single, debugDescription: "Not a checksum: \(text)")
        }
        self = value
    }

    public func encode(to encoder: any Encoder) throws {
        var single = encoder.singleValueContainer()
        try single.encode(description)
    }
}

public enum LengthUnit: String, Codable, Sendable, Hashable {
    case millimeters = "mm"
    case centimeters = "cm"
    case inches = "in"

    /// Multiply by this to get millimeters.
    public var millimeters: Double {
        switch self {
        case .millimeters: 1
        case .centimeters: 10
        case .inches: 25.4
        }
    }
}

/// Counts a site reports, shown as it reports them.
public struct CatalogMetrics: Hashable, Codable, Sendable {
    public var likes: Int?
    public var downloads: Int?
    public var makes: Int?
    public var views: Int?
    public var comments: Int?
    /// Models made from this one, as the source counts them.
    public var remixes: Int?
    /// How many people saved it to a collection.
    public var collects: Int?
    public init(likes: Int? = nil, downloads: Int? = nil, makes: Int? = nil, views: Int? = nil, comments: Int? = nil, remixes: Int? = nil, collects: Int? = nil) {
        self.likes = likes
        self.downloads = downloads
        self.makes = makes
        self.views = views
        self.comments = comments
        self.remixes = remixes
        self.collects = collects
    }

    var isEmpty: Bool { [likes, downloads, makes, views, comments, remixes, collects].allSatisfy { $0 == nil } }
}

/// A size in millimeters, Z up.
public struct Dimensions: Hashable, Codable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(x: Double, y: Double, z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public init?(_ values: [Double]?) {
        guard let values, values.count == 3 else { return nil }
        self.init(x: values[0], y: values[1], z: values[2])
    }

    public var volume: Double { x * y * z }

    /// Whether this fits a build volume, turned on the bed if that helps. Height can't turn:
    /// a model's up is its maker's choice.
    public func fit(in volume: Dimensions) -> Fit {
        guard z <= volume.z else { return .tooBig }
        if x <= volume.x && y <= volume.y { return .fits }
        if y <= volume.x && x <= volume.y { return .fitsTurned }
        return .tooBig
    }

    public enum Fit: Sendable, Hashable {
        case fits
        /// Fits once turned 90° on the bed.
        case fitsTurned
        case tooBig

        public var fits: Bool { self != .tooBig }
    }
}
