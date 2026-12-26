// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Where a dimension's value came from (forge D-45). Every number Forge uses to build a
/// model says which of these it is, so the accuracy of a part is visible.
public enum DimensionSource: String, Codable, Sendable, CaseIterable {
    /// The person's own measurement: calipers, a ruler, a spec sheet.
    case typed
    /// Two points on the LiDAR depth map, unprojected into the world.
    case lidar
    /// Read off a reconstructed model (Object Capture or photogrammetry).
    case scan
    /// Suggested by a model from a description or photos. Never outranks a measurement.
    case aiInferred
}

/// What a Create session is for (forge D-45 update, 2026-12-12): a part made to fit, or a
/// copy of an object's shape. Inputs (words, measurements, typed numbers, photos, AI) are
/// tools either goal can use; both work fully without AI.
public enum CaptureGoal: String, Codable, Sendable, CaseIterable {
    /// A part made to fit: a template with its dimensions.
    case part
    /// A copy of an object's shape: a mesh from photos or an Object Capture walk-around.
    case scan

    /// The goal a capture saved with one of the five modes before the update had: Scan stays
    /// Scan, and Measure, Describe, Hybrid and Custom all made a part. `nil` for anything else.
    public init?(legacyMode: String) {
        switch legacyMode {
        case "scan": self = .scan
        case "part", "measure", "describe", "hybrid", "custom": self = .part
        default: return nil
        }
    }

    /// Reads a goal, or one of the old modes, mapped.
    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let goal = CaptureGoal(legacyMode: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown capture goal \(raw)"))
        }
        self = goal
    }
}

/// How much AI takes part in a capture (forge D-45): it changes the instructions and the weight
/// given to AI versus measured data, never a technical knob.
public enum AIAssistance: String, Codable, Sendable, CaseIterable, Comparable {
    case off, help, lead

    private var rank: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (a: Self, b: Self) -> Bool { a.rank < b.rank }
}

/// Which AI this device and account can use (forge D-45): none, Apple's on-device model
/// (free, private), or cloud models (opt-in, later a subscription, D-38).
public enum AITier: String, Codable, Sendable, CaseIterable, Comparable {
    case none, onDevice, cloud

    /// The highest assistance this tier allows: Off with no AI, Help with the on-device model
    /// (small: it can suggest and fill), Lead with cloud models (generation, gap-filling).
    public var maximumAssistance: AIAssistance {
        switch self {
        case .none: .off
        case .onDevice: .help
        case .cloud: .lead
        }
    }

    /// `wanted`, lowered to what this tier allows.
    public func clamp(_ wanted: AIAssistance) -> AIAssistance { min(wanted, maximumAssistance) }

    private var rank: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (a: Self, b: Self) -> Bool { a.rank < b.rank }
}

/// One value for a dimension, from one source. A dimension can have several (fused):
/// a LiDAR reading first, then the caliper reading that replaces it.
public struct DimensionReading: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    /// Millimeters (forge D-15).
    public var valueMM: Double
    public var source: DimensionSource
    /// Plus or minus, in millimeters, when the source can state it. `nil` for a typed value
    /// given without a tolerance and for anything inferred.
    public var toleranceMM: Double?
    public var taken: Date
    /// AI produced or changed this value (an inference, or a sensor reading AI corrected).
    /// Always shown with an "AI" mark (forge D-45).
    public var ai: Bool
    /// Which AI, for the label: "Apple on device", "Claude" (forge D-45, D-51).
    public var aiProvider: String?

    public init(id: UUID = UUID(), valueMM: Double, source: DimensionSource, toleranceMM: Double? = nil, taken: Date = .now, ai: Bool = false,
                aiProvider: String? = nil) {
        self.id = id
        self.valueMM = valueMM
        self.source = source
        self.toleranceMM = toleranceMM
        self.taken = taken
        self.ai = ai || source == .aiInferred || aiProvider != nil
        self.aiProvider = aiProvider
    }

    private enum CodingKeys: String, CodingKey { case id, valueMM, source, toleranceMM, taken, ai, aiProvider }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let source = try c.decode(DimensionSource.self, forKey: .source)
        self.init(
            id: try c.decode(UUID.self, forKey: .id),
            valueMM: try c.decode(Double.self, forKey: .valueMM),
            source: source,
            toleranceMM: try c.decodeIfPresent(Double.self, forKey: .toleranceMM),
            taken: try c.decode(Date.self, forKey: .taken),
            ai: try c.decodeIfPresent(Bool.self, forKey: .ai) ?? false,
            aiProvider: try c.decodeIfPresent(String.self, forKey: .aiProvider)
        )
    }

    /// How much to trust a reading, for ranking and for showing it.
    public enum Confidence: Int, Comparable, Sendable {
        /// Guessed, with no measurement behind it.
        case inferred
        /// Measured by a sensor, within its tolerance.
        case estimated
        /// Measured by the person.
        case measured

        public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    /// AI-touched readings count as inferred, whatever sensor they started from: a value the
    /// person or a sensor measured always outranks one AI produced or changed.
    public var confidence: Confidence {
        if ai { return .inferred }
        switch source {
        case .typed: return .measured
        case .lidar, .scan: return .estimated
        case .aiInferred: return .inferred
        }
    }
}

/// A dimension that matters for the part ("hole diameter", "overall width"), with every
/// reading taken for it.
public struct PartDimension: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    /// What it measures, in the person's words or a prompt's.
    public var label: String
    /// The prompt this answers (`"holeDiameter"`), so the prompt isn't asked again.
    public var prompt: String?
    public var readings: [DimensionReading]

    public init(id: UUID = UUID(), label: String, prompt: String? = nil, readings: [DimensionReading] = []) {
        self.id = id
        self.label = label
        self.prompt = prompt
        self.readings = readings
    }

    /// The reading the model is built from: the person's own measurement first (their latest,
    /// since a second typed value is a correction), then the sensor reading with the smallest
    /// tolerance, then anything inferred. `nil` while the dimension is still wanted.
    public var best: DimensionReading? {
        readings.max { a, b in
            if a.confidence != b.confidence { return a.confidence < b.confidence }
            if a.confidence == .estimated {
                let ta = a.toleranceMM ?? .infinity, tb = b.toleranceMM ?? .infinity
                if ta != tb { return ta > tb }
            }
            return a.taken < b.taken
        }
    }
}

/// A photo taken from the Create camera, stored in the capture's `photos/` folder.
public struct CapturePhoto: Codable, Sendable, Hashable {
    /// Path relative to the capture folder, e.g. `photos/photo-001.heic`.
    public var file: String
    public var taken: Date
    /// The depth kept with it, if any.
    public var depth: CapturePhotoDepth?

    public init(file: String, taken: Date, depth: CapturePhotoDepth? = nil) {
        self.file = file
        self.taken = taken
        self.depth = depth
    }
}

/// Where a photo's depth is (`spec/capture.schema.json` › `depth`): inside the photo (Scan's
/// HEICs from the LiDAR camera), or a 16-bit PNG of millimeters and an intrinsics JSON in the
/// capture's `depth/` (Part's ARKit stills; not in `photos/`, which reconstruction reads whole).
public struct CapturePhotoDepth: Codable, Sendable, Hashable {
    /// The depth map is inside the photo file, as HEIC auxiliary depth data.
    public var embedded: Bool
    /// The depth PNG, relative to the capture folder, e.g. `depth/photo-001.png`.
    public var file: String?
    /// Its intrinsics JSON, relative to the capture folder, e.g. `depth/photo-001.json`.
    public var intrinsics: String?

    /// Depth inside the photo.
    public static let embedded = CapturePhotoDepth(embedded: true)

    /// Depth in files in the capture's `depth/`.
    public init(file: String, intrinsics: String) {
        self.init(embedded: false, file: file, intrinsics: intrinsics)
    }

    init(embedded: Bool, file: String? = nil, intrinsics: String? = nil) {
        self.embedded = embedded
        self.file = file
        self.intrinsics = intrinsics
    }

    enum CodingKeys: String, CodingKey { case embedded, file, intrinsics }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        embedded = try c.decodeIfPresent(Bool.self, forKey: .embedded) ?? false
        file = try c.decodeIfPresent(String.self, forKey: .file)
        intrinsics = try c.decodeIfPresent(String.self, forKey: .intrinsics)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        if embedded { try c.encode(true, forKey: .embedded) }
        try c.encodeIfPresent(file, forKey: .file)
        try c.encodeIfPresent(intrinsics, forKey: .intrinsics)
    }
}

/// A model reconstructed from a capture's images (forge `docs/scanning.md`).
public struct CaptureModel: Codable, Sendable, Hashable {
    /// Path relative to the capture folder, e.g. `model.usdz`.
    public var file: String
    public var detail: ReconstructionDetail
    /// `device` or `mac`.
    public var reconstructedOn: String
    public var created: Date

    public init(file: String, detail: ReconstructionDetail, reconstructedOn: String, created: Date = .now) {
        self.file = file
        self.detail = detail
        self.reconstructedOn = reconstructedOn
        self.created = created
    }
}

/// What one Create session gathered: the description, photos, an Object Capture image set,
/// and the dimensions with their sources. Saved as `capture.json` in
/// `captures/<timestamp>/` inside a project (forge D-12, D-45; schema in `spec/`).
public struct CaptureRecord: Codable, Sendable, Hashable {
    public static let fileName = "capture.json"
    public static let currentFormat = 1

    public var format: Int
    public var id: UUID
    public var created: Date
    /// The part in the person's words ("a hook for a 25 mm rail").
    public var description: String
    public var photos: [CapturePhoto]
    /// The Object Capture images folder, relative to the capture folder, if a guided capture ran.
    public var objectCaptureImages: String?
    public var dimensions: [PartDimension]
    /// What the capture was for. Captures saved before the goals were introduced carry a
    /// `mode` instead, read as its goal (`CaptureGoal(legacyMode:)`).
    public var goal: CaptureGoal?
    /// How much AI the person allowed in this capture.
    public var aiAssistance: AIAssistance?
    /// The part the person picked under Make It As, by its raw name (`"spacer"`); `nil` while
    /// the description's words pick it.
    public var partShape: String?
    /// The model reconstructed from the images, once there is one.
    public var model: CaptureModel?

    public init(
        id: UUID = UUID(),
        created: Date = .now,
        description: String = "",
        photos: [CapturePhoto] = [],
        objectCaptureImages: String? = nil,
        dimensions: [PartDimension] = [],
        goal: CaptureGoal? = nil,
        aiAssistance: AIAssistance? = nil,
        partShape: String? = nil,
        model: CaptureModel? = nil
    ) {
        self.format = Self.currentFormat
        self.id = id
        self.created = created
        self.description = description
        self.photos = photos
        self.objectCaptureImages = objectCaptureImages
        self.dimensions = dimensions
        self.goal = goal
        self.aiAssistance = aiAssistance
        self.partShape = partShape
        self.model = model
    }

    enum CodingKeys: String, CodingKey {
        case format, id, created, description, photos, objectCaptureImages, dimensions, goal, aiAssistance, partShape, model
        /// Written before the goals (forge D-45 update); read, never written.
        case mode
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.decode(Int.self, forKey: .format)
        id = try c.decode(UUID.self, forKey: .id)
        created = try c.decode(Date.self, forKey: .created)
        description = try c.decode(String.self, forKey: .description)
        photos = try c.decode([CapturePhoto].self, forKey: .photos)
        objectCaptureImages = try c.decodeIfPresent(String.self, forKey: .objectCaptureImages)
        dimensions = try c.decode([PartDimension].self, forKey: .dimensions)
        goal = try c.decodeIfPresent(CaptureGoal.self, forKey: .goal) ?? c.decodeIfPresent(CaptureGoal.self, forKey: .mode)
        aiAssistance = try c.decodeIfPresent(AIAssistance.self, forKey: .aiAssistance)
        partShape = try c.decodeIfPresent(String.self, forKey: .partShape)
        model = try c.decodeIfPresent(CaptureModel.self, forKey: .model)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(format, forKey: .format)
        try c.encode(id, forKey: .id)
        try c.encode(created, forKey: .created)
        try c.encode(description, forKey: .description)
        try c.encode(photos, forKey: .photos)
        try c.encodeIfPresent(objectCaptureImages, forKey: .objectCaptureImages)
        try c.encode(dimensions, forKey: .dimensions)
        try c.encodeIfPresent(goal, forKey: .goal)
        try c.encodeIfPresent(aiAssistance, forKey: .aiAssistance)
        try c.encodeIfPresent(partShape, forKey: .partShape)
        try c.encodeIfPresent(model, forKey: .model)
    }

    public var isEmpty: Bool {
        description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && photos.isEmpty && objectCaptureImages == nil
            && dimensions.allSatisfy(\.readings.isEmpty)
    }
}

/// Names and file formats for what Forge writes into a project (forge D-12, `architecture.md`
/// "Data layout"): only `forge.json` and Forge's own subfolders.
public enum ProjectLayout {
    public static let forgeFileName = "forge.json"
    public static let capturesFolder = "captures"
    public static let photosFolder = "photos"
    public static let objectCaptureImagesFolder = "images"
    public static let objectCaptureCheckpointFolder = "checkpoint"

    /// `captures/2026-12-10T1532`: a capture folder's path inside its project, from when it
    /// was taken (UTC, so two devices never disagree about the name).
    public static func captureFolder(for date: Date) -> String {
        "\(capturesFolder)/\(timestamp(date))"
    }

    /// `2026-12-10T1532` in UTC.
    public static func timestamp(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        func two(_ n: Int?) -> String { n.map { $0 < 10 ? "0\($0)" : "\($0)" } ?? "00" }
        return "\(c.year ?? 0)-\(two(c.month))-\(two(c.day))T\(two(c.hour))\(two(c.minute))"
    }

    /// `photos/photo-007.heic`.
    public static func photoFile(index: Int, fileExtension: String = "heic") -> String {
        let number = String(index)
        let padded = String(repeating: "0", count: max(0, 3 - number.count)) + number
        return "\(photosFolder)/photo-\(padded).\(fileExtension)"
    }

    /// A folder name for a new project from a description: its first words, without
    /// characters Files or iCloud reject, at most `maxLength` characters. `nil` if nothing usable is left.
    public static func projectFolderName(from description: String, maxLength: Int = 40) -> String? {
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters).union(.newlines)
        let cleaned = description.unicodeScalars.map { forbidden.contains($0) ? " " : String($0) }.joined()
        let words = cleaned.split(whereSeparator: \.isWhitespace)
        var name = ""
        for word in words {
            let next = name.isEmpty ? String(word) : name + " " + word
            if next.count > maxLength { break }
            name = next
        }
        if name.isEmpty, let first = words.first { name = String(first.prefix(maxLength)) }
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        guard !name.isEmpty else { return nil }
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// `name`, or `name 2`, `name 3`, … : the first that `exists` says is free.
    public static func uniqueName(_ name: String, exists: (String) -> Bool) -> String {
        guard exists(name) else { return name }
        var n = 2
        while exists("\(name) \(n)") { n += 1 }
        return "\(name) \(n)"
    }
}

/// The `forge.json` Forge writes into a project it creates. Kept small until the full schema
/// lands in `spec/` (forge D-42); readers ignore keys they don't know.
public struct ForgeProjectFile: Codable, Sendable, Hashable {
    public var format: Int
    public var name: String
    public var created: Date
    /// Capture folders, relative to the project.
    public var captures: [String]
    /// Where imported files came from (share sheet, links, Files), so attribution and the
    /// way back to the original travel with the project (D-33, D-42).
    public var sources: [ImportedSource]?

    public init(name: String, created: Date = .now, captures: [String] = [], sources: [ImportedSource]? = nil) {
        self.format = 1
        self.name = name
        self.created = created
        self.captures = captures
        self.sources = sources
    }
}

/// One imported file and where it came from.
public struct ImportedSource: Codable, Sendable, Hashable {
    /// The file, relative to the project.
    public var file: String?
    /// The page or download link it came from, if any.
    public var url: URL?
    /// The page's title or the shared item's name, as the sharing app gave it.
    public var title: String?
    public var author: String?
    public var license: String?
    public var imported: Date

    public init(file: String?, url: URL? = nil, title: String? = nil, author: String? = nil, license: String? = nil, imported: Date = .now) {
        self.file = file
        self.url = url
        self.title = title
        self.author = author
        self.license = license
        self.imported = imported
    }
}

public extension JSONEncoder {
    /// How Forge writes its JSON files: sorted keys, pretty, ISO 8601 dates, so they diff well.
    static var forge: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

public extension JSONDecoder {
    static var forge: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
