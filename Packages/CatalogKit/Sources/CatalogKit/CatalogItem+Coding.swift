// SPDX-License-Identifier: MPL-2.0
import Foundation

// CatalogItem's JSON is forge's shared catalogue item, `spec/catalog-item.schema.json` (forge
// D-29), whose field names follow schema.org 3DModel; `spec/catalog-item.md` maps them to the
// Swift names here. Writers leave out empty and default values; readers skip what they don't
// know (unknown fields, flags and setting ids), so a newer writer doesn't break this app.
//
// Items saved or cached before the shared format (Swift's synthesized shape, with `title`
// where the shared one has `name`) still decode, so the person's Saved list survives. So do
// Originals saved when a simple shape was a `shape` recipe rather than a `generator`: the recipe
// is read as the Basic Shape generator at its defaults (`LegacyShape`).

extension CatalogItem {
    private enum Keys: String, CodingKey {
        case id, name, description, instructions, url, creator, license, image, encoding, links, keywords, categories
        case dateCreated, datePublished, dateModified, isBasedOn, size, printing, shape, generator, metrics, flags, extras
    }

    private enum PrintingKeys: String, CodingKey { case tested, notes, material, nozzle, time, weight, printer, parts, settings }

    /// The synthesized shape CatalogItem had before the shared format.
    private enum LegacyKeys: String, CodingKey {
        case title, summary, images, files, pageURL, dimensions, tags, notes, testPrinted, published
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        if !c.contains(.name), try decoder.container(keyedBy: LegacyKeys.self).contains(.title) {
            try self.init(legacy: decoder)
            return
        }
        let printing = c.contains(.printing) ? try c.nestedContainer(keyedBy: PrintingKeys.self, forKey: .printing) : nil
        self.init(
            id: try c.decode(ID.self, forKey: .id),
            title: try c.decode(String.self, forKey: .name),
            summary: try c.decodeIfPresent(String.self, forKey: .description),
            instructions: try c.decodeIfPresent(String.self, forKey: .instructions),
            creator: try c.decodeIfPresent(CatalogCreator.self, forKey: .creator),
            license: try c.decode(CatalogLicense.self, forKey: .license),
            images: try c.decodeIfPresent([CatalogImage].self, forKey: .image) ?? [],
            files: try c.decodeIfPresent([CatalogFile].self, forKey: .encoding) ?? [],
            links: try c.decodeIfPresent([CatalogLink].self, forKey: .links) ?? [],
            pageURL: try c.decodeIfPresent(URL.self, forKey: .url),
            dimensions: try c.decodeIfPresent(Dimensions.self, forKey: .size),
            tags: try c.decodeIfPresent([String].self, forKey: .keywords) ?? [],
            categories: try c.decodeIfPresent([String].self, forKey: .categories) ?? [],
            notes: try printing?.decodeIfPresent([String].self, forKey: .notes) ?? [],
            testPrinted: try printing?.decodeIfPresent(Bool.self, forKey: .tested) ?? false,
            material: try printing?.decodeIfPresent(String.self, forKey: .material),
            nozzle: try printing?.decodeIfPresent(Double.self, forKey: .nozzle),
            printMinutes: try printing?.decodeIfPresent(Double.self, forKey: .time),
            filamentGrams: try printing?.decodeIfPresent(Double.self, forKey: .weight),
            testPrinter: try printing?.decodeIfPresent(String.self, forKey: .printer),
            parts: try printing?.decodeIfPresent(Int.self, forKey: .parts),
            printSettings: try printing?.decodeIfPresent([String: CatalogSettingValue].self, forKey: .settings) ?? [:],
            created: try CatalogDate.decode(c, .dateCreated),
            published: try CatalogDate.decode(c, .datePublished),
            modified: try CatalogDate.decode(c, .dateModified),
            basedOn: try c.decodeIfPresent([CatalogReference].self, forKey: .isBasedOn) ?? [],
            generator: try c.decodeIfPresent(CatalogGenerator.self, forKey: .generator)
                ?? c.decodeIfPresent(LegacyShape.self, forKey: .shape)?.generator,
            metrics: try c.decodeIfPresent(CatalogMetrics.self, forKey: .metrics),
            flags: Set((try c.decodeIfPresent([String].self, forKey: .flags) ?? []).compactMap(Flag.init(rawValue:))),
            extras: try c.decodeIfPresent([String: String].self, forKey: .extras) ?? [:]
        )
    }

    private init(legacy decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        let l = try decoder.container(keyedBy: LegacyKeys.self)
        self.init(
            id: try c.decode(ID.self, forKey: .id),
            title: try l.decode(String.self, forKey: .title),
            summary: try l.decodeIfPresent(String.self, forKey: .summary),
            creator: try c.decodeIfPresent(CatalogCreator.self, forKey: .creator),
            license: try c.decode(CatalogLicense.self, forKey: .license),
            images: try l.decodeIfPresent([CatalogImage].self, forKey: .images) ?? [],
            files: try l.decodeIfPresent([CatalogFile].self, forKey: .files) ?? [],
            links: try c.decodeIfPresent([CatalogLink].self, forKey: .links) ?? [],
            pageURL: try l.decodeIfPresent(URL.self, forKey: .pageURL),
            dimensions: try l.decodeIfPresent(Dimensions.self, forKey: .dimensions),
            tags: try l.decodeIfPresent([String].self, forKey: .tags) ?? [],
            categories: try c.decodeIfPresent([String].self, forKey: .categories) ?? [],
            notes: try l.decodeIfPresent([String].self, forKey: .notes) ?? [],
            testPrinted: try l.decodeIfPresent(Bool.self, forKey: .testPrinted) ?? false,
            published: try l.decodeIfPresent(Date.self, forKey: .published),
            generator: try c.decodeIfPresent(LegacyShape.self, forKey: .shape)?.generator,
            metrics: try c.decodeIfPresent(CatalogMetrics.self, forKey: .metrics),
            flags: Set((try c.decodeIfPresent([String].self, forKey: .flags) ?? []).compactMap(Flag.init(rawValue:))),
            extras: try c.decodeIfPresent([String: String].self, forKey: .extras) ?? [:]
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .name)
        try c.encodeIfPresent(summary, forKey: .description)
        try c.encodeIfPresent(instructions, forKey: .instructions)
        try c.encodeIfPresent(pageURL, forKey: .url)
        try c.encodeIfPresent(creator, forKey: .creator)
        try c.encode(license, forKey: .license)
        if !images.isEmpty { try c.encode(images, forKey: .image) }
        if !files.isEmpty { try c.encode(files, forKey: .encoding) }
        if !links.isEmpty { try c.encode(links, forKey: .links) }
        if !tags.isEmpty { try c.encode(tags, forKey: .keywords) }
        if !categories.isEmpty { try c.encode(categories, forKey: .categories) }
        if let created { try c.encode(CatalogDate.day(created), forKey: .dateCreated) }
        if let published { try c.encode(CatalogDate.text(published), forKey: .datePublished) }
        if let modified { try c.encode(CatalogDate.text(modified), forKey: .dateModified) }
        if !basedOn.isEmpty { try c.encode(basedOn, forKey: .isBasedOn) }
        try c.encodeIfPresent(dimensions, forKey: .size)
        if testPrinted || !notes.isEmpty || material != nil || nozzle != nil || printMinutes != nil || filamentGrams != nil
            || testPrinter != nil || parts != nil || !printSettings.isEmpty {
            var p = c.nestedContainer(keyedBy: PrintingKeys.self, forKey: .printing)
            if testPrinted { try p.encode(true, forKey: .tested) }
            if !notes.isEmpty { try p.encode(notes, forKey: .notes) }
            try p.encodeIfPresent(material, forKey: .material)
            try p.encodeIfPresent(nozzle, forKey: .nozzle)
            try p.encodeIfPresent(printMinutes, forKey: .time)
            try p.encodeIfPresent(filamentGrams, forKey: .weight)
            try p.encodeIfPresent(testPrinter, forKey: .printer)
            try p.encodeIfPresent(parts, forKey: .parts)
            if !printSettings.isEmpty { try p.encode(printSettings, forKey: .settings) }
        }
        try c.encodeIfPresent(generator, forKey: .generator)
        if let metrics, !metrics.isEmpty {
            try c.encode(metrics, forKey: .metrics)
        }
        if !flags.isEmpty { try c.encode(flags.map(\.rawValue).sorted(), forKey: .flags) }
        if !extras.isEmpty { try c.encode(extras, forKey: .extras) }
    }
}

/// The shared format's dates: `dateCreated` is a day, `datePublished` a day or an instant. A
/// midnight-UTC instant is written as its day, so a day read in is written back the same.
enum CatalogDate {
    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    static func parse(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        if parts.count == 3, text.count == 10 {
            return utc.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        }
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: text)
    }

    static func day(_ date: Date) -> String {
        let d = utc.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
    }

    static func text(_ date: Date) -> String {
        if utc.startOfDay(for: date) == date { return day(date) }
        let formatter = ISO8601DateFormatter()
        if date.timeIntervalSince1970.rounded() != date.timeIntervalSince1970 {
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        }
        return formatter.string(from: date)
    }

    static func decode<K: CodingKey>(_ container: KeyedDecodingContainer<K>, _ key: K) throws -> Date? {
        guard let text = try container.decodeIfPresent(String.self, forKey: key) else { return nil }
        guard let date = parse(text) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "Not a date: \(text)")
        }
        return date
    }
}

extension CatalogReference: Codable {
    public init(from decoder: any Decoder) throws {
        let single = try decoder.singleValueContainer()
        if let text = try? single.decode(String.self) {
            guard let url = URL(string: text) else {
                throw DecodingError.dataCorruptedError(in: single, debugDescription: "Not a URL: \(text)")
            }
            self = .page(url)
        } else {
            self = .item(try single.decode(CatalogItem.ID.self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var single = encoder.singleValueContainer()
        switch self {
        case .page(let url): try single.encode(url)
        case .item(let id): try single.encode(id)
        }
    }
}

extension CatalogSettingValue: Codable {
    public init(from decoder: any Decoder) throws {
        let single = try decoder.singleValueContainer()
        if let flag = try? single.decode(Bool.self) {
            self = .flag(flag)
        } else if let number = try? single.decode(Double.self) {
            self = .number(number)
        } else {
            self = .text(try single.decode(String.self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var single = encoder.singleValueContainer()
        switch self {
        case .number(let value): try single.encode(value)
        case .text(let value): try single.encode(value)
        case .flag(let value): try single.encode(value)
        }
    }
}

// The parts' shared names (`contentUrl`, `encodingFormat`…), with the names they had before as
// a fallback for items saved earlier.

extension CatalogImage {
    private enum Keys: String, CodingKey { case contentUrl, thumbnailUrl, url, thumbnail }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(
            url: try c.decodeIfPresent(URL.self, forKey: .contentUrl) ?? c.decode(URL.self, forKey: .url),
            thumbnail: try c.decodeIfPresent(URL.self, forKey: .thumbnailUrl) ?? c.decodeIfPresent(URL.self, forKey: .thumbnail)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(url, forKey: .contentUrl)
        try c.encodeIfPresent(thumbnail, forKey: .thumbnailUrl)
    }
}

extension CatalogLink {
    private enum Keys: String, CodingKey { case name, url, title }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(
            title: try c.decodeIfPresent(String.self, forKey: .name) ?? c.decode(String.self, forKey: .title),
            url: try c.decode(URL.self, forKey: .url)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(title, forKey: .name)
        try c.encode(url, forKey: .url)
    }
}

extension CatalogFile {
    private enum Keys: String, CodingKey {
        case name, contentUrl, encodingFormat, contentSize, units, size, thumbnailUrl, dateModified, downloads, checksum
        case url, format, bytes, dimensions
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(
            name: try c.decode(String.self, forKey: .name),
            url: try c.decodeIfPresent(URL.self, forKey: .contentUrl) ?? c.decode(URL.self, forKey: .url),
            format: try c.decodeIfPresent(String.self, forKey: .encodingFormat) ?? c.decodeIfPresent(String.self, forKey: .format),
            bytes: try c.decodeIfPresent(Int.self, forKey: .contentSize) ?? c.decodeIfPresent(Int.self, forKey: .bytes),
            units: try c.decodeIfPresent(LengthUnit.self, forKey: .units) ?? .millimeters,
            dimensions: try c.decodeIfPresent(Dimensions.self, forKey: .size) ?? c.decodeIfPresent(Dimensions.self, forKey: .dimensions),
            thumbnail: try c.decodeIfPresent(URL.self, forKey: .thumbnailUrl),
            modified: try CatalogDate.decode(c, .dateModified),
            downloads: try c.decodeIfPresent(Int.self, forKey: .downloads),
            checksum: try c.decodeIfPresent(CatalogChecksum.self, forKey: .checksum)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(name, forKey: .name)
        try c.encode(url, forKey: .contentUrl)
        try c.encode(format, forKey: .encodingFormat)
        try c.encodeIfPresent(bytes, forKey: .contentSize)
        if units != .millimeters { try c.encode(units, forKey: .units) }
        try c.encodeIfPresent(dimensions, forKey: .size)
        try c.encodeIfPresent(thumbnail, forKey: .thumbnailUrl)
        if let modified { try c.encode(CatalogDate.text(modified), forKey: .dateModified) }
        try c.encodeIfPresent(downloads, forKey: .downloads)
        try c.encodeIfPresent(checksum, forKey: .checksum)
    }
}

/// A simple shape as Originals described one before they were Basic Shape presets (forge
/// `catalog/originals.json` until format 2's `generator`): a kind and its parameters' defaults.
/// Read only, as the Basic Shape generator (forge D-61) with those values.
private struct LegacyShape: Decodable {
    struct Parameter: Decodable {
        var name: String
        var `default`: Double
    }

    var kind: String
    var parameters: [Parameter]

    var generator: CatalogGenerator {
        // Basic Shape names its kinds in snake case; the recipe named one in camel case.
        let shape = kind == "hexPrism" ? "hex_prism" : kind
        var values: [String: CatalogSettingValue] = ["shape": .text(shape)]
        for parameter in parameters { values[parameter.name] = .number(parameter.default) }
        return CatalogGenerator(id: "basic-shape", version: 1, values: values)
    }
}
