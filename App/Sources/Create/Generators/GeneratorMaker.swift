// SPDX-License-Identifier: AGPL-3.0-only
import CryptoKit
import Foundation
import ModelViewer
import ProjectFormat
import ProjectStore
import Sampo3DGeometry

/// Saves what a generator made, from its editor or Make a Part: a project with the model in its
/// next iteration folder (`vN/<name>.stl`) and, beside it, the run that made it
/// (`generator.json`, forge `spec/generator-run.schema.json`), so it can be made again.
enum GeneratorMaker {
    /// The run's file name in the iteration folder.
    static let runFileName = "generator.json"

    /// What making saved, and the parts for the plate.
    struct Made {
        var saved: ScanModelSession.Saved
        /// One plate object per part, where the generator put it: a box and its lid side by side.
        var objects: [ImportedObject]
    }

    /// Make a Part: builds `plan`'s part with its generator, saves it into the capture's own
    /// project, and gives its parts for the plate.
    @MainActor static func make(_ plan: PartPlan, from session: CaptureSession, to location: ProjectLocation,
                                context: GeneratorContext = GeneratorContext()) async throws -> Made {
        let (result, manifest) = try await plan.build(context: context)
        let name = session.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (plan.shape?.title ?? manifest.title) : session.description
        let saved = try await save(result, manifest: manifest, name: name, from: session, to: location)
        return Made(saved: saved, objects: result.plateObjects(named: name, manifest: manifest))
    }

    /// Writes `result` into `session`'s project (the one it was continued from, or a new one in
    /// `location`), or else into a new draft's of its own named `name`, so the person's draft in
    /// Create stays as it is. Returns where the model is.
    @MainActor static func save(_ result: GeneratorResult, manifest: GeneratorManifest, name: String,
                                from session: CaptureSession? = nil, to location: ProjectLocation) async throws -> ScanModelSession.Saved {
        guard !result.parts.isEmpty else { throw MakeError.nothingMade }
        let session = session ?? {
            let draft = CaptureSession()
            draft.description = name
            return draft
        }()
        let fileName = ProjectLayout.projectFolderName(from: name) ?? manifest.title
        let fm = FileManager.default
        let iteration = await session.nextIteration()
        let folder = session.staging.appendingPathComponent(iteration, isDirectory: true)
        let fonts = Generators.fonts
        try await Task.detached(priority: .userInitiated) {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let stl = try result.mesh.stlData(header: "Thingforge generator: \(manifest.id)")
            try stl.write(to: folder.appendingPathComponent("\(fileName).stl"))
            let record = run(of: result, manifest: manifest, file: "\(fileName).stl", stl: stl, fonts: fonts, created: .now)
            try JSONEncoder.forge.encode(record).write(to: folder.appendingPathComponent(runFileName))
        }.value
        let project = try await session.save(to: location, iteration: iteration)
        return ScanModelSession.Saved(project: project, model: project.appendingPathComponent("\(iteration)/\(fileName).stl"),
                                      location: session.destination(orNew: location))
    }

    /// The run for one STL holding every part: one output per part, each naming that file.
    static func run(of result: GeneratorResult, manifest: GeneratorManifest, file: String, stl: Data,
                    fonts: [GeneratorFont], created: Date) -> Run {
        let fileHash = sha256(stl)
        let usedFonts = result.values.values.compactMap(\.string).compactMap { id in fonts.first { $0.id == id } }
        return Run(
            generator: .init(id: manifest.id, version: manifest.version, manifest: sha256(manifest.json)),
            core: Generators.coreVersion,
            values: result.values,
            fonts: usedFonts.map { .init(id: $0.id, sha256: $0.sha256, source: $0.isBundled ? "bundled" : "device", name: $0.name) },
            outputs: result.parts.map { part in
                let box = part.stats.bounds ?? GeneratorStats.Bounds(min: .zero, max: .zero)
                return .init(id: part.id, file: file, sha256: fileHash, volume: part.stats.volume,
                             bounds: .init(min: [Double(box.min.x), Double(box.min.y), Double(box.min.z)],
                                           max: [Double(box.max.x), Double(box.max.y), Double(box.max.z)]),
                             pieces: max(1, part.stats.pieceCount))
            },
            app: .init(name: "Thingforge", version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0",
                       platform: "ios"),
            created: created)
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// A generator run (forge `spec/generator-run.schema.json`, `run`, format 1).
    struct Run: Codable, Sendable, Equatable {
        struct Generator: Codable, Sendable, Equatable {
            var id: String
            var version: Int
            /// SHA-256 of the manifest as Sampo3D hands it to the app.
            var manifest: String
        }

        struct Font: Codable, Sendable, Equatable {
            var id: String
            var sha256: String
            /// `bundled` or `device`.
            var source: String
            var name: String?
        }

        struct Output: Codable, Sendable, Equatable {
            struct Bounds: Codable, Sendable, Equatable {
                var min: [Double]
                var max: [Double]
            }

            var id: String
            var file: String
            var sha256: String
            var volume: Double
            var bounds: Bounds
            var pieces: Int
        }

        struct App: Codable, Sendable, Equatable {
            var name: String
            var version: String
            var platform: String
        }

        var format = 1
        var generator: Generator
        var core: String
        var values: GeneratorValues
        var fonts: [Font]
        var outputs: [Output]
        var app: App
        var created: Date
    }

    enum MakeError: LocalizedError {
        case nothingMade

        var errorDescription: String? {
            switch self {
            case .nothingMade: String(localized: "The generator made nothing to print.", table: "Create",
                                      comment: "Generator editor: a build with no parts")
            }
        }
    }
}
