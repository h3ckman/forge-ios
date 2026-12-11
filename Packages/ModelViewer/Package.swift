// swift-tools-version: 6.2
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

// The plate canvas and its geometry (forge docs/ui-design.md, "PlateCanvas"). Apple-only:
// RealityKit draws; everything the canvas decides (import, transforms, lay flat, fit,
// camera, picking, gizmo drags) is plain Swift + simd and tested with `swift test`.
let package = Package(
    name: "ModelViewer",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "ModelViewer", targets: ["ModelViewer"])],
    targets: [
        .target(name: "ModelViewer", resources: [.process("Resources")]),
        .testTarget(
            name: "ModelViewerTests",
            dependencies: ["ModelViewer"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
