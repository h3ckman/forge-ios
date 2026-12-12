// swift-tools-version: 6.2
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

// The plate canvas and its geometry (forge docs/ui-design.md, "PlateCanvas"). Apple-only:
// RealityKit draws, or ViewportKit's wgpu renderer behind a developer setting (forge D-56);
// everything the canvas decides (import, transforms, lay flat, fit,
// camera, picking, gizmo drags) is plain Swift + simd and tested with `swift test`.
let package = Package(
    name: "ModelViewer",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "ModelViewer", targets: ["ModelViewer"]),
        // The plate drawn with ViewportKit's wgpu renderer (forge D-56). Only the app links it:
        // the Quick Look extensions use ModelViewer for previews and never draw the plate.
        .library(name: "ModelViewerWGPU", targets: ["ModelViewerWGPU"]),
    ],
    dependencies: [
        // SlicerKit's GCodeKitUI links the same release; one copy of the renderer in the app (ViewportKit VK-13).
        .package(url: "https://github.com/h3ckman/ViewportKit", .upToNextMinor(from: "0.2.0")),
    ],
    targets: [
        .target(name: "ModelViewer", resources: [.process("Resources")]),
        .target(name: "ModelViewerWGPU", dependencies: ["ModelViewer", .product(name: "ViewportKitRender", package: "ViewportKit")],
                resources: [.process("Resources")]),
        .testTarget(name: "ModelViewerWGPUTests", dependencies: ["ModelViewerWGPU", "ModelViewer"]),
        .testTarget(
            name: "ModelViewerTests",
            dependencies: ["ModelViewer"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
