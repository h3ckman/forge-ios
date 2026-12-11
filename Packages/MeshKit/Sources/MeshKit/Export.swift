// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Where a model came from and how it was made, written into its 3MF metadata and its recipe
/// (forge D-42: provenance travels with the file).
public struct Provenance: Codable, Sendable, Hashable {
    public var title: String
    /// "Forge" and its version.
    public var application: String
    public var created: Date
    /// One line on the source: "Object Capture scan, reconstructed on this iPhone (reduced detail)".
    public var source: String

    public init(title: String, application: String, created: Date = .now, source: String) {
        self.title = title
        self.application = application
        self.created = created
        self.source = source
    }
}

/// Binary STL: no units in the format; the numbers are millimeters, as slicers assume.
public enum STLWriter {
    public static func data(for mesh: Mesh, header: String = "Forge MeshKit") -> Data {
        var data = Data(capacity: 84 + mesh.faces.count * 50)
        var head = Array(header.utf8.prefix(80))
        // A header starting "solid" makes some readers take the file for ASCII.
        if head.starts(with: Array("solid".utf8)) { head = Array("binary ".utf8) + head.prefix(73) }
        head += [UInt8](repeating: 0, count: 80 - head.count)
        data.append(contentsOf: head)
        append(UInt32(mesh.faces.count), to: &data)
        for f in mesh.faces {
            let n = mesh.normal(of: f)
            for v in [n, mesh.positions[f.a], mesh.positions[f.b], mesh.positions[f.c]] {
                append(Float(v.x), to: &data)
                append(Float(v.y), to: &data)
                append(Float(v.z), to: &data)
            }
            append(UInt16(0), to: &data)
        }
        return data
    }

    static func append(_ v: UInt32, to data: inout Data) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    static func append(_ v: UInt16, to data: inout Data) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    static func append(_ v: Float, to data: inout Data) { append(v.bitPattern, to: &data) }
}

/// Reads binary and ASCII STL, for replaying a recipe from a saved mesh and for tests.
public enum STLReader {
    public enum ReadError: Error, Equatable { case malformed }

    public static func mesh(from data: Data) throws -> Mesh {
        let triangles: [Vec3]
        if data.count >= 84, 84 + Int(readUInt32(data, at: 80)) * 50 == data.count {
            let count = Int(readUInt32(data, at: 80))
            var points: [Vec3] = []
            points.reserveCapacity(count * 3)
            for t in 0..<count {
                let base = 84 + t * 50 + 12
                for k in 0..<3 {
                    let o = base + k * 12
                    points.append(Vec3(Double(readFloat(data, at: o)), Double(readFloat(data, at: o + 4)), Double(readFloat(data, at: o + 8))))
                }
            }
            triangles = points
        } else {
            guard let text = String(data: data, encoding: .utf8) else { throw ReadError.malformed }
            var points: [Vec3] = []
            for line in text.split(whereSeparator: \.isNewline) {
                let parts = line.split(whereSeparator: \.isWhitespace)
                guard parts.first == "vertex", parts.count == 4,
                      let x = Double(parts[1]), let y = Double(parts[2]), let z = Double(parts[3]) else { continue }
                points.append(Vec3(x, y, z))
            }
            guard points.count % 3 == 0 else { throw ReadError.malformed }
            triangles = points
        }
        let faces = stride(from: 0, to: triangles.count, by: 3).map { Face($0, $0 + 1, $0 + 2) }
        return Mesh(positions: triangles, faces: faces)
    }

    static func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self)) }
    }

    static func readFloat(_ data: Data, at offset: Int) -> Float { Float(bitPattern: readUInt32(data, at: offset)) }
}

/// A 3MF package with one object, in millimeters, carrying its provenance as metadata.
public enum ThreeMFWriter {
    public static func data(for mesh: Mesh, provenance: Provenance) -> Data {
        var zip = ZipWriter()
        zip.add("[Content_Types].xml", Data(contentTypes.utf8))
        zip.add("_rels/.rels", Data(relationships.utf8))
        zip.add("3D/3dmodel.model", model(mesh, provenance))
        return zip.finish()
    }

    static let contentTypes = """
    <?xml version="1.0" encoding="UTF-8"?>
    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
     <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
     <Default Extension="model" ContentType="application/vnd.ms-package.3dmanufacturing-3dmodel+xml"/>
    </Types>
    """

    static let relationships = """
    <?xml version="1.0" encoding="UTF-8"?>
    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
     <Relationship Target="/3D/3dmodel.model" Id="rel0" Type="http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel"/>
    </Relationships>
    """

    static func model(_ mesh: Mesh, _ provenance: Provenance) -> Data {
        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <model unit="millimeter" xml:lang="en-US" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02">
         <metadata name="Title">\(escape(provenance.title))</metadata>
         <metadata name="Application">\(escape(provenance.application))</metadata>
         <metadata name="CreationDate">\(Self.date(provenance.created))</metadata>
         <metadata name="Description">\(escape(provenance.source))</metadata>
         <resources>
          <object id="1" type="model">
           <mesh>
            <vertices>

        """
        xml.reserveCapacity(xml.utf8.count + mesh.positions.count * 48 + mesh.faces.count * 40)
        for p in mesh.positions {
            xml += "     <vertex x=\"\(number(p.x))\" y=\"\(number(p.y))\" z=\"\(number(p.z))\"/>\n"
        }
        xml += "    </vertices>\n    <triangles>\n"
        for f in mesh.faces {
            xml += "     <triangle v1=\"\(f.a)\" v2=\"\(f.b)\" v3=\"\(f.c)\"/>\n"
        }
        xml += """
            </triangles>
           </mesh>
          </object>
         </resources>
         <build>
          <item objectid="1"/>
         </build>
        </model>

        """
        return Data(xml.utf8)
    }

    /// Four decimals: a tenth of a micron, far below what a printer resolves.
    static func number(_ v: Double) -> String {
        let r = (v * 10_000).rounded() / 10_000
        return r == 0 ? "0" : String(r)
    }

    static func date(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}

/// A zip archive with stored (uncompressed) entries: all a 3MF needs, and readable by every
/// zip reader.
struct ZipWriter {
    private var body = Data()
    private var directory = Data()
    private var count: UInt16 = 0

    mutating func add(_ name: String, _ contents: Data) {
        let nameBytes = Array(name.utf8)
        let crc = CRC32.checksum(contents)
        let offset = UInt32(body.count)
        // Local file header.
        put32(0x0403_4b50, &body); put16(20, &body); put16(0x0800, &body); put16(0, &body)
        put16(0, &body); put16(0x21, &body)  // 1980-01-01 00:00
        put32(crc, &body); put32(UInt32(contents.count), &body); put32(UInt32(contents.count), &body)
        put16(UInt16(nameBytes.count), &body); put16(0, &body)
        body.append(contentsOf: nameBytes)
        body.append(contents)
        // Central directory entry.
        put32(0x0201_4b50, &directory); put16(20, &directory); put16(20, &directory); put16(0x0800, &directory); put16(0, &directory)
        put16(0, &directory); put16(0x21, &directory)
        put32(crc, &directory); put32(UInt32(contents.count), &directory); put32(UInt32(contents.count), &directory)
        put16(UInt16(nameBytes.count), &directory); put16(0, &directory); put16(0, &directory)
        put16(0, &directory); put16(0, &directory); put32(0, &directory); put32(offset, &directory)
        directory.append(contentsOf: nameBytes)
        count += 1
    }

    mutating func finish() -> Data {
        var out = body
        let directoryOffset = UInt32(out.count)
        out.append(directory)
        put32(0x0605_4b50, &out); put16(0, &out); put16(0, &out)
        put16(count, &out); put16(count, &out)
        put32(UInt32(directory.count), &out); put32(directoryOffset, &out); put16(0, &out)
        return out
    }

    private func put16(_ v: UInt16, _ d: inout Data) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
    private func put32(_ v: UInt32, _ d: inout Data) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
}

enum CRC32 {
    static let table: [UInt32] = (0..<256).map { n in
        var c = UInt32(n)
        for _ in 0..<8 { c = c & 1 != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        return c
    }

    static func checksum(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        data.withUnsafeBytes { bytes in
            for b in bytes { c = table[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        }
        return c ^ 0xFFFF_FFFF
    }
}
