// swift-tools-version: 6.4
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

// The plate canvas and its geometry (forge docs/ui-design.md, "PlateCanvas"). Apple-only:
// Sampo3D's camera and input move it (forge D-52) and its wgpu renderer draws it (forge D-56);
// everything the canvas decides (import, transforms, lay flat, fit, picking, gizmo drags) is
// plain Swift + simd and tested with `swift test`.
let package = Package(
    name: "ModelViewer",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "ModelViewer", targets: ["ModelViewer"]),
        // The plate drawn with Sampo3D's wgpu renderer (forge D-56). Only the app links it:
        // the Quick Look extensions use ModelViewer for previews and never draw the plate.
        .library(name: "ModelViewerWGPU", targets: ["ModelViewerWGPU"]),
    ],
    dependencies: [
        // Sampo3D (forge D-52), the 3D library the app links once: the camera and input here, the
        // plate's renderer in ModelViewerWGPU, and its generators in the app target
        // (Sampo3DGeometry), from the same release (Sampo3D VK-13).
        .package(url: "https://github.com/h3ckman/sampo-3d", .upToNextMinor(from: "0.4.0")),
    ],
    targets: [
        .target(name: "ModelViewer", dependencies: [.product(name: "Sampo3D", package: "sampo-3d")],
                resources: [.process("Resources")]),
        .target(name: "ModelViewerWGPU", dependencies: ["ModelViewer", .product(name: "Sampo3DRender", package: "sampo-3d")],
                resources: [.process("Resources")]),
        .testTarget(name: "ModelViewerWGPUTests", dependencies: ["ModelViewerWGPU", "ModelViewer",
                                                                .product(name: "Sampo3D", package: "sampo-3d")]),
        .testTarget(
            name: "ModelViewerTests",
            dependencies: ["ModelViewer", .product(name: "Sampo3D", package: "sampo-3d")],
            resources: [.copy("Fixtures")]
        ),
    ]
)
