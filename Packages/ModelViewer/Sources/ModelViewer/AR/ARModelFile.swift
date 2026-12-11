// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd
#if canImport(USDKit)
import USDKit
#endif

/// A model as a USDZ for AR Quick Look: life size (`ARPlacement.placedMesh`, metres, Y-up,
/// standing on the origin), flat-shaded, one plain material, drawn from both sides because
/// STL files often carry faces wound the wrong way. The stage says `metersPerUnit = 1`
/// and `upAxis = "Y"` itself, so no viewer has to guess the units. AR Quick Look supplies the
/// coaching, surface finding, placement, shadow and tracking messages.
public enum ARModelFile {
    #if canImport(USDKit)
    /// Writes `mesh` (mm, Z-up) to `<directory>/<name>.usdz`, replacing a file of that name.
    /// Quick Look titles its view with the file name, so the file carries the model's name.
    @available(iOS 27, macOS 27, *)
    public static func write(_ mesh: TriangleMesh, name: String, in directory: URL) throws -> URL {
        let stage = try USDStage(string: usda(mesh))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: fileName(for: name))
        try? FileManager.default.removeItem(at: url)
        try stage.exportPackage(to: url)
        return url
    }
    #endif

    /// `name` made safe as a file name, with the `.usdz` extension.
    public static func fileName(for name: String) -> String {
        let cleaned = name
            .components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters).union(.newlines))
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".")))
        let base = cleaned.isEmpty ? "Model" : String(cleaned.prefix(100))
        return base + ".usdz"
    }

    /// The model as a USD text layer: `mesh` (mm, Z-up) placed life size in metres, Y-up.
    public static func usda(_ mesh: TriangleMesh) -> String {
        let placed = ARPlacement.placedMesh(mesh)
        let b = placed.bounds
        let triangles = placed.indices.count / 3
        var s = String()
        s.reserveCapacity(placed.positions.count * 40 + placed.indices.count * 48 + 1024)
        s += """
        #usda 1.0
        (
            defaultPrim = "Model"
            metersPerUnit = 1
            upAxis = "Y"
        )

        def Xform "Model" (
            kind = "component"
        )
        {
            def Mesh "Mesh" (
                prepend apiSchemas = ["MaterialBindingAPI"]
            )
            {
                float3[] extent = [\(tuple(SIMD3<Float>(b.min))), \(tuple(SIMD3<Float>(b.max)))]
                int[] faceVertexCounts = [
        """
        s += Array(repeating: "3", count: triangles).joined(separator: ",")
        s += "]\n        int[] faceVertexIndices = ["
        s += placed.indices.prefix(triangles * 3).map(String.init).joined(separator: ",")
        s += "]\n        point3f[] points = ["
        s += placed.positions.map(tuple).joined(separator: ",")
        // One normal per triangle corner (face-varying), the face's own: printed facets stay flat.
        s += "]\n        normal3f[] normals = ["
        var normals: [String] = []
        normals.reserveCapacity(triangles * 3)
        for t in 0..<triangles {
            let p = placed.positions, i = placed.indices
            let c = simd_cross(p[Int(i[3 * t + 1])] - p[Int(i[3 * t])], p[Int(i[3 * t + 2])] - p[Int(i[3 * t])])
            let n = tuple(simd_length(c) > 0 ? simd_normalize(c) : SIMD3<Float>(0, 1, 0))
            normals.append(n); normals.append(n); normals.append(n)
        }
        s += normals.joined(separator: ",")
        s += """
        ] (
                    interpolation = "faceVarying"
                )
                uniform token subdivisionScheme = "none"
                uniform bool doubleSided = 1
                rel material:binding = </Model/Material>
            }

            def Material "Material"
            {
                token outputs:surface.connect = </Model/Material/Surface.outputs:surface>

                def Shader "Surface"
                {
                    uniform token info:id = "UsdPreviewSurface"
                    color3f inputs:diffuseColor = (0.62, 0.68, 0.75)
                    float inputs:metallic = 0
                    float inputs:roughness = 0.55
                    token outputs:surface
                }
            }
        }

        """
        return s
    }

    private static func tuple(_ v: SIMD3<Float>) -> String { "(\(v.x),\(v.y),\(v.z))" }
}
