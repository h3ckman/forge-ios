// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat

/// The samples only the rebuilt screens show (forge `docs/plans/done/ui-overhaul/11-demo.md`): a
/// scan project, and a draft for Create's Continue. They have their own marker beside the
/// samples, so the original samples and `DemoContent.version` stay as they are, and they go
/// again when the rebuilt screens are off.
extension DemoContent {
    /// Bumped when the rebuilt screens' samples change, so devices write them again.
    static let rebuiltVersion = 1
    /// The sample scan's project folder.
    static let scanProjectName = "Cabinet Knob"

    /// Writes the scan project with the rebuilt screens on (unless this version is already
    /// there), and removes it with them off. Call it after `write(to:now:fresh:)`, which
    /// replaces the folder when the original samples change.
    static func writeRebuiltSamples(_ rebuilt: Bool, to root: URL = folder, now: Date = .now) throws {
        let fm = FileManager.default
        let marker = root.appendingPathComponent(".rebuilt-samples-version")
        let project = root.appendingPathComponent(scanProjectName, isDirectory: true)
        guard rebuilt else {
            try? fm.removeItem(at: project)
            try? fm.removeItem(at: marker)
            return
        }
        if (try? String(contentsOf: marker, encoding: .utf8)) == String(rebuiltVersion), fm.fileExists(atPath: project.path) { return }
        try? fm.removeItem(at: project)

        let created = now.addingTimeInterval(-86_400)
        let captureFolder = ProjectLayout.captureFolder(for: created)
        let capture = project.appendingPathComponent(captureFolder, isDirectory: true)
        let version = project.appendingPathComponent("v1", isDirectory: true)
        try fm.createDirectory(at: capture, withIntermediateDirectories: true)
        try fm.createDirectory(at: version, withIntermediateDirectories: true)
        try JSONEncoder.forge.encode(ForgeProjectFile(name: scanProjectName, created: created, captures: [captureFolder]))
            .write(to: project.appendingPathComponent(ProjectLayout.forgeFileName))
        let record = CaptureRecord(
            created: created,
            description: String(localized: "A cabinet knob", table: "Shared", comment: "Demo mode: the sample scan's description"),
            dimensions: [
                PartDimension(label: DimensionPrompt.width.label, prompt: DimensionPrompt.width.id,
                              readings: [DimensionReading(valueMM: 32, source: .lidar, toleranceMM: 2, taken: created)]),
                PartDimension(label: DimensionPrompt.height.label, prompt: DimensionPrompt.height.id,
                              readings: [DimensionReading(valueMM: 22, source: .typed, taken: created)]),
            ],
            goal: .scan
        )
        try JSONEncoder.forge.encode(record).write(to: capture.appendingPathComponent(CaptureRecord.fileName))
        let model = version.appendingPathComponent("\(scanProjectName).stl")
        try DemoGeometry.stl(DemoGeometry.knob(), name: scanProjectName).write(to: model)
        try? fm.setAttributes([.modificationDate: created], ofItemAtPath: model.path)
        try Data(String(rebuiltVersion).utf8).write(to: marker)
    }

    /// The draft in progress that Create's Continue shows in demo mode: a hook to fit a rail,
    /// with a measurement taken with LiDAR and one typed.
    @MainActor static func draft(now: Date = .now) -> CaptureSession {
        let taken = now.addingTimeInterval(-3600)
        return CaptureSession(record: CaptureRecord(
            created: taken,
            description: String(localized: "A wall hook for a 30 mm rail", table: "Shared", comment: "Demo mode: the sample draft's description"),
            dimensions: [
                PartDimension(label: DimensionPrompt.holdsWidth.label, prompt: DimensionPrompt.holdsWidth.id,
                              readings: [DimensionReading(valueMM: 30, source: .typed, taken: taken)]),
                PartDimension(label: DimensionPrompt.width.label, prompt: DimensionPrompt.width.id,
                              readings: [DimensionReading(valueMM: 42, source: .lidar, toleranceMM: 3, taken: taken)]),
            ],
            goal: .part
        ))
    }
}

extension DemoGeometry {
    /// A cabinet knob, 32 mm across and 22 mm tall: a stem widening to a domed cap, turned
    /// about Z.
    static func knob(segments: Int = 64) -> [Triangle] {
        let profile: [(r: Double, z: Double)] = [(0, 0), (9, 0), (9, 6), (12, 8), (16, 12), (16, 17), (13, 21), (0, 22)]
        func point(_ r: Double, _ z: Double, _ i: Int) -> SIMD3<Double> {
            let angle = Double(i % segments) / Double(segments) * 2 * .pi
            return SIMD3(r * cos(angle), r * sin(angle), z)
        }
        var triangles: [Triangle] = []
        for (a, b) in zip(profile, profile.dropFirst()) {
            for i in 0..<segments {
                let a0 = point(a.r, a.z, i), a1 = point(a.r, a.z, i + 1)
                let b0 = point(b.r, b.z, i), b1 = point(b.r, b.z, i + 1)
                // On the axis a ring is one point: one triangle per step there, not a sliver.
                if a.r > 0 { triangles.append((a0, a1, b1)) }
                if b.r > 0 { triangles.append((a0, b1, b0)) }
            }
        }
        return triangles
    }
}
