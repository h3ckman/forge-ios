// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import CryptoKit
import Foundation
import ProjectFormat
import ProjectStore
import Sampo3DGeometry

/// Saves what a generator made, as Make a Part's result is saved: a new project with the model
/// in its first iteration folder (`v1/<name>.stl`) and, beside it, the run that made it
/// (`generator.json`, forge `spec/generator-run.schema.json`), so it can be made again.
enum GeneratorMaker {
    /// The run's file name in the iteration folder.
    static let runFileName = "generator.json"

    /// Writes `result` into a new project named `name` in `location`, from a draft of its own
    /// so the person's draft in Create stays as it is. Returns where the model is.
    @MainActor static func save(_ result: GeneratorResult, manifest: GeneratorManifest, name: String,
                                to location: ProjectLocation) async throws -> ScanModelSession.Saved {
        guard !result.parts.isEmpty else { throw MakeError.nothingMade }
        let session = CaptureSession()
        session.description = name
        let fileName = ProjectLayout.projectFolderName(from: name) ?? manifest.title
        let fm = FileManager.default
        let iteration = ProjectLayout.nextIterationFolder { fm.fileExists(atPath: session.staging.appendingPathComponent($0).path) }
        let folder = session.staging.appendingPathComponent(iteration, isDirectory: true)
        let fonts = Generators.fonts
        try await Task.detached(priority: .userInitiated) {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let stl = mesh(of: result).stl(header: "Thingforge generator: \(manifest.id)")
            try stl.write(to: folder.appendingPathComponent("\(fileName).stl"))
            let record = run(of: result, manifest: manifest, file: "\(fileName).stl", stl: stl, fonts: fonts, created: .now)
            try JSONEncoder.forge.encode(record).write(to: folder.appendingPathComponent(runFileName))
        }.value
        let project = try await session.save(to: location)
        return ScanModelSession.Saved(project: project, model: project.appendingPathComponent("\(iteration)/\(fileName).stl"),
                                      location: location)
    }

    /// Every part as one mesh, millimeters and Z up, as the core made it.
    static func mesh(of result: GeneratorResult) -> ShapeMesh {
        var positions: [SIMD3<Double>] = []
        var faces: [SIMD3<Int>] = []
        for part in result.parts {
            for piece in part.mesh.parts {
                let offset = positions.count
                positions += piece.positions.map { SIMD3<Double>($0) }
                faces += stride(from: 0, to: piece.indices.count - 2, by: 3).map { i in
                    SIMD3(offset + Int(piece.indices[i]), offset + Int(piece.indices[i + 1]), offset + Int(piece.indices[i + 2]))
                }
            }
        }
        return ShapeMesh(positions: positions, faces: faces)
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
