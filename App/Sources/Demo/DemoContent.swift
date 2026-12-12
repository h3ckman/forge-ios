// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import UIKit
import PrinterKit
import ProjectFormat

/// The sample projects of demo mode, made on the device from code: a twisted vase with a
/// slice of it, a gear and a calibration cube. Thingforge's own designs, under
/// CC BY-NC-SA 4.0 like every Thingforge Original (forge D-23).
///
/// They live in the app's Application Support folder, never in the person's projects
/// folder or the app's Documents (which Files shows), and are written again when the
/// samples change.
enum DemoContent {
    /// Bumped when the samples change, so devices write them again.
    static let version = 1

    static var folder: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Sample Projects", isDirectory: true)
    }

    static let license = "CC BY-NC-SA 4.0"
    static let author = "Thingforge"

    /// Writes the samples unless this version is already there; `fresh` writes them again
    /// (each UI test run starts from the same samples).
    static func write(to root: URL = folder, now: Date = .now, fresh: Bool = false) throws {
        let marker = root.appendingPathComponent(".samples-version")
        if !fresh, (try? String(contentsOf: marker, encoding: .utf8)) == String(version) { return }
        let fm = FileManager.default
        try? fm.removeItem(at: root)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)

        let vase = DemoGeometry.Vase()
        let sliced = now.addingTimeInterval(-2 * 3600)
        let vaseFolder = try project("Twisted Vase", in: root, created: now.addingTimeInterval(-3 * 86_400),
                                     models: ["Twisted Vase.stl": DemoGeometry.stl(vase.mesh(), name: "Twisted Vase")])
        let gcode = DemoGeometry.vaseGCode(vase, thumbnail: DemoGeometry.vaseThumbnail(vase))
        let slice = vaseFolder.appendingPathComponent("slices/\(sliceFolderName(sliced))", isDirectory: true)
        try fm.createDirectory(at: slice, withIntermediateDirectories: true)
        try Data(gcode.text.utf8).write(to: slice.appendingPathComponent(DemoPrinter.sampleFile))
        try sliceRecord(gcode, created: sliced).write(to: slice.appendingPathComponent("slice.json"))
        try Data(hardwareNote.utf8).write(to: slice.appendingPathComponent("hardware.md"))
        try? fm.setAttributes([.modificationDate: sliced], ofItemAtPath: slice.appendingPathComponent(DemoPrinter.sampleFile).path)

        _ = try project("Desk Gear", in: root, created: now.addingTimeInterval(-6 * 86_400),
                        models: ["Desk Gear.stl": DemoGeometry.stl(DemoGeometry.gear(), name: "Desk Gear")])
        _ = try project("Calibration Cube", in: root, created: now.addingTimeInterval(-9 * 86_400),
                        models: ["Calibration Cube.stl": DemoGeometry.stl(DemoGeometry.cube(), name: "Calibration Cube")])

        try Data(String(version).utf8).write(to: marker)
    }

    /// A project folder with its `forge.json` (the samples' author and licence) and models.
    private static func project(_ name: String, in root: URL, created: Date, models: [String: Data]) throws -> URL {
        let folder = root.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sources = models.keys.sorted().map {
            ImportedSource(file: $0, url: URL(string: "https://thingforge.app"), title: name, author: author, license: license, imported: created)
        }
        try JSONEncoder.forge.encode(ForgeProjectFile(name: name, created: created, sources: sources))
            .write(to: folder.appendingPathComponent(ProjectLayout.forgeFileName))
        for (file, data) in models {
            let url = folder.appendingPathComponent(file)
            try data.write(to: url)
            try? FileManager.default.setAttributes([.modificationDate: created], ofItemAtPath: url.path)
        }
        return folder
    }

    private static func sliceFolderName(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HHmm"
        return "\(formatter.string(from: date))_sample_0.20-vase_generic-pla"
    }

    /// `slice.json` in the app's format, naming the sample generator as the engine: the
    /// sample G-code is drawn by code, not sliced.
    private static func sliceRecord(_ gcode: DemoGeometry.GCode, created: Date) throws -> Data {
        let record: [String: Any] = [
            "format": "forge.slice", "version": 1,
            "created": ISO8601DateFormatter().string(from: created),
            "engine": ["id": "thingforge-sample", "name": "Thingforge sample", "version": String(version), "revision": 0, "license": license],
            "slicerKit": ["version": "none"],
            "profiles": [] as [Any],
            "common": ["layer_height": DemoGeometry.layerHeight, "spiral_mode": true],
            "estimate": ["durationSeconds": DemoPrinter.sampleDuration, "filamentGrams": gcode.grams,
                         "filamentMeters": gcode.millimeters / 1000, "layers": gcode.layers],
            "warnings": [] as [Any],
            "printer": ["name": String(localized: "Workshop"), "connector": ConnectorID.demo.rawValue,
                        "hardware": ["nozzleDiameter": 0.4, "loadedMaterial": "PLA", "buildPlate": "textured PEI"]],
            "gcode": DemoPrinter.sampleFile,
        ]
        return try JSONSerialization.data(withJSONObject: record, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    private static let hardwareNote = """
        # Hardware

        - Printer: Workshop (simulated, Thingforge demo)
        - Nozzle: 0.4 mm brass
        - Material: PLA
        - Build plate: textured PEI

        """
}

/// The sample models and G-code, as geometry.
enum DemoGeometry {
    static let layerHeight = 0.2
    /// The printer's bed centre, where the vase is printed.
    static let center = SIMD2<Double>(110, 110)

    typealias Triangle = (SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)

    /// A vase whose cross-section is an eight-lobed star that bulges and twists as it rises.
    struct Vase {
        var height = 90.0
        var lobes = 8.0
        /// Turns of twist from base to rim.
        var twist = 1.0 / 6

        func radius(_ angle: Double, at z: Double) -> Double {
            let t = z / height
            let base = 22 + 10 * sin(.pi * (0.15 + 0.95 * t))
            return base * (1 + 0.085 * cos(lobes * (angle - t * twist * 2 * .pi)))
        }

        /// The surface as triangles, closed at the base and rim. 96 steps around: at 128,
        /// OrcaSlicer 2.5.3 fails the vase with a bare "Errors" (h3ckman/SlicerKit#66).
        func mesh(rings: Int = 61, segments: Int = 96) -> [Triangle] {
            var triangles: [Triangle] = []
            func point(_ i: Int, _ ring: Int) -> SIMD3<Double> {
                let angle = Double(i % segments) / Double(segments) * 2 * .pi
                let z = Double(ring) / Double(rings - 1) * height
                let r = radius(angle, at: z)
                return SIMD3(r * cos(angle), r * sin(angle), z)
            }
            for ring in 0..<(rings - 1) {
                for i in 0..<segments {
                    let a = point(i, ring), b = point(i + 1, ring), c = point(i + 1, ring + 1), d = point(i, ring + 1)
                    triangles.append((a, b, c))
                    triangles.append((a, c, d))
                }
            }
            let bottom = SIMD3<Double>(0, 0, 0), top = SIMD3<Double>(0, 0, height)
            for i in 0..<segments {
                triangles.append((bottom, point(i + 1, 0), point(i, 0)))
                triangles.append((top, point(i, rings - 1), point(i + 1, rings - 1)))
            }
            return triangles
        }
    }

    /// A 20-tooth spur gear, 60 mm across and 8 mm thick, with a 10 mm bore.
    static func gear(teeth: Int = 20, thickness: Double = 8) -> [Triangle] {
        let steps = teeth * 12
        let bore = 5.0
        func outer(_ i: Int) -> Double {
            // Each tooth: a flat top, flanks and a flat root, as a trapezoid wave.
            let phase = Double(i % 12) / 12
            switch phase {
            case ..<0.25: return 30
            case ..<0.42: return 30 - (phase - 0.25) / 0.17 * 4.5
            case ..<0.83: return 25.5
            default: return 25.5 + (phase - 0.83) / 0.17 * 4.5
            }
        }
        func p(_ i: Int, _ r: Double, _ z: Double) -> SIMD3<Double> {
            let angle = Double(i % steps) / Double(steps) * 2 * .pi
            return SIMD3(r * cos(angle), r * sin(angle), z)
        }
        var triangles: [Triangle] = []
        for i in 0..<steps {
            let (o0, o1) = (outer(i), outer(i + 1))
            // Top and bottom faces: the ring between the bore and the teeth.
            triangles.append((p(i, bore, thickness), p(i, o0, thickness), p(i + 1, o1, thickness)))
            triangles.append((p(i, bore, thickness), p(i + 1, o1, thickness), p(i + 1, bore, thickness)))
            triangles.append((p(i, bore, 0), p(i + 1, o1, 0), p(i, o0, 0)))
            triangles.append((p(i, bore, 0), p(i + 1, bore, 0), p(i + 1, o1, 0)))
            // Outer wall and bore wall.
            triangles.append((p(i, o0, 0), p(i + 1, o1, 0), p(i + 1, o1, thickness)))
            triangles.append((p(i, o0, 0), p(i + 1, o1, thickness), p(i, o0, thickness)))
            triangles.append((p(i, bore, 0), p(i + 1, bore, thickness), p(i + 1, bore, 0)))
            triangles.append((p(i, bore, 0), p(i, bore, thickness), p(i + 1, bore, thickness)))
        }
        return triangles
    }

    /// A 20 mm cube.
    static func cube(size: Double = 20) -> [Triangle] {
        let s = size
        let v = [SIMD3<Double>(0, 0, 0), SIMD3(s, 0, 0), SIMD3(s, s, 0), SIMD3(0, s, 0),
                 SIMD3(0, 0, s), SIMD3(s, 0, s), SIMD3(s, s, s), SIMD3(0, s, s)]
        let faces = [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7), (0, 1, 5), (0, 5, 4),
                     (1, 2, 6), (1, 6, 5), (2, 3, 7), (2, 7, 6), (3, 0, 4), (3, 4, 7)]
        return faces.map { (v[$0.0], v[$0.1], v[$0.2]) }
    }

    /// Binary STL, millimetres, Z up.
    static func stl(_ triangles: [Triangle], name: String) -> Data {
        var data = Data()
        var header = Array("Thingforge sample: \(name), \(DemoContent.license)".utf8.prefix(80))
        header += Array(repeating: 0, count: 80 - header.count)
        data.append(contentsOf: header)
        func append(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        func append(_ v: SIMD3<Double>) {
            for c in [Float(v.x), Float(v.y), Float(v.z)] { append(c.bitPattern) }
        }
        append(UInt32(triangles.count))
        for (a, b, c) in triangles {
            let n = cross(b - a, c - a)
            let length = (n * n).sum().squareRoot()
            append(length > 0 ? n / length : SIMD3(0, 0, 1))
            append(a); append(b); append(c)
            data.append(contentsOf: [0, 0])
        }
        return data
    }

    private static func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
    }

    struct GCode {
        var text: String
        var millimeters: Double
        var grams: Double
        var layers: Int
    }

    /// The vase printed in spiral mode: three solid bottom layers of rings, then one
    /// continuous wall rising 0.2 mm a turn. Klipper-flavoured, relative extrusion.
    static func vaseGCode(_ vase: Vase, thumbnail: Data?) -> GCode {
        let width = 0.45, filamentArea = Double.pi * 0.875 * 0.875
        let perMillimeter = width * layerHeight / filamentArea
        let pointsPerTurn = 120
        var body: [String] = []
        body.reserveCapacity(80_000)
        var extruded = 0.0
        var last = SIMD2<Double>(center.x, center.y)
        func f(_ v: Double) -> String { String(format: "%.3f", v) }
        func move(to p: SIMD2<Double>, z: Double? = nil, extrude: Bool) {
            let d = ((p - last) * (p - last)).sum().squareRoot()
            var line = "G1 X\(f(p.x)) Y\(f(p.y))"
            if let z { line += " Z\(f(z))" }
            if extrude {
                let e = d * perMillimeter
                extruded += e
                line += " E\(String(format: "%.5f", e))"
            }
            body.append(line)
            last = p
        }
        func point(_ angle: Double, z: Double, inset: Double = 0) -> SIMD2<Double> {
            let r = max(0.5, vase.radius(angle, at: z) - inset)
            return SIMD2(center.x + r * cos(angle), center.y + r * sin(angle))
        }

        let bottomLayers = 3
        let layers = Int((vase.height / layerHeight).rounded())
        for layer in 0..<bottomLayers {
            let z = Double(layer + 1) * layerHeight
            body.append(";LAYER_CHANGE")
            body.append(";Z:\(f(z))")
            body.append(";HEIGHT:\(f(layerHeight))")
            body.append("G1 Z\(f(z)) F600")
            var inset = 0.0
            while vase.radius(0, at: z) - inset > 2 {
                if inset == 0 { body.append(";TYPE:Outer wall") }
                if inset == width { body.append(";TYPE:Bottom surface") }
                move(to: point(0, z: z, inset: inset), extrude: false)
                for i in 1...pointsPerTurn {
                    move(to: point(Double(i) / Double(pointsPerTurn) * 2 * .pi, z: z, inset: inset), extrude: true)
                }
                inset += width
            }
        }
        // The spiral wall: z rises with the angle, one layer a turn.
        body.append(";TYPE:Outer wall")
        move(to: point(0, z: Double(bottomLayers) * layerHeight), extrude: false)
        for layer in bottomLayers..<layers {
            let z0 = Double(layer) * layerHeight
            body.append(";LAYER_CHANGE")
            body.append(";Z:\(f(z0 + layerHeight))")
            body.append(";HEIGHT:\(f(layerHeight))")
            for i in 1...pointsPerTurn {
                let fraction = Double(i) / Double(pointsPerTurn)
                let z = z0 + fraction * layerHeight
                move(to: point(fraction * 2 * .pi, z: z), z: z, extrude: true)
            }
        }
        let millimeters = extruded
        let grams = millimeters / 1000 * 2.98
        let duration = Duration.seconds(DemoPrinter.sampleDuration)
        let time = duration.formatted(.units(allowed: [.hours, .minutes, .seconds], width: .narrow))

        var header = [
            "; generated by Thingforge sample \(DemoContent.version)",
            "; A Thingforge sample (\(DemoContent.license)): drawn by code for demo mode, not sliced.",
            ";",
        ]
        if let thumbnail {
            let base64 = thumbnail.base64EncodedString()
            header.append("; THUMBNAIL_BLOCK_START")
            header.append("; thumbnail begin 300x300 \(base64.count)")
            var index = base64.startIndex
            while index < base64.endIndex {
                let end = base64.index(index, offsetBy: 78, limitedBy: base64.endIndex) ?? base64.endIndex
                header.append("; " + base64[index..<end])
                index = end
            }
            header.append("; thumbnail end")
            header.append("; THUMBNAIL_BLOCK_END")
        }
        let summary = [
            "; estimated printing time (normal mode) = \(time)",
            "; total layer number = \(layers)",
            "; filament used [mm] = \(String(format: "%.2f", millimeters))",
            "; filament used [g] = \(String(format: "%.2f", grams))",
            "; layer_height = \(layerHeight)",
            "; nozzle_diameter = 0.4",
            "; filament_diameter = 1.75",
            "; filament_colour = #E0531B",
            "; printable_area = 0x0,220x0,220x220,0x220",
            "; printable_height = 250",
        ]
        let start = ["M140 S60", "M104 S210", "M190 S60", "M109 S210", "G28", "M83", "G90", "G1 Z5 F3000"]
        let end = ["G1 E-2 F2400", "G91", "G1 Z10 F600", "G90", "M104 S0", "M140 S0", "M107", "M84"]
        let text = (header + summary + [";"] + start + body + end + [";"] + summary).joined(separator: "\n") + "\n"
        return GCode(text: text, millimeters: millimeters, grams: grams, layers: layers)
    }

    /// The vase from a little above, as the slicer's thumbnail: one line a few layers apart,
    /// in the accent colour, darker towards the base.
    static func vaseThumbnail(_ vase: Vase, side: CGFloat = 300) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            let cg = context.cgContext
            let scale = side * 0.82 / vase.height
            let tilt = 0.32
            let originY = side * 0.92
            cg.setLineWidth(1.6)
            cg.setLineJoin(.round)
            var z = 0.0
            while z <= vase.height {
                let t = z / vase.height
                let path = CGMutablePath()
                for i in 0...96 {
                    let angle = Double(i) / 96 * 2 * .pi
                    let r = vase.radius(angle, at: z)
                    let point = CGPoint(x: side / 2 + r * cos(angle) * scale, y: originY - z * scale + r * sin(angle) * scale * tilt)
                    if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                cg.addPath(path)
                cg.setStrokeColor(UIColor(red: 0.62 + 0.38 * t, green: 0.24 + 0.18 * t, blue: 0.08 + 0.1 * t, alpha: 1).cgColor)
                cg.strokePath()
                z += 2.5
            }
        }
        return image.pngData()
    }
}
