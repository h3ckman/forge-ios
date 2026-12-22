// swift-tools-version: 6.4
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// The Create camera (forge D-45, D-08): one engine at a time, by goal and device: ARKit with LiDAR
// depth for Part, AVFoundation for Scan and without LiDAR, a fake engine on frames from code or a
// recording for tests and previews, nothing in the Simulator. Apple-only, MPL-2.0 (D-23): written from
// scratch, no AGPL-derived code. Everything it decides (unprojecting depth, tolerances,
// angle coverage, capture hints) is plain Swift + simd, tested with `swift test` on the Mac.
// Scans: Object Capture's images become a model with `PhotogrammetrySession`, read back from
// USDZ with Sampo3D's readers (forge D-52) in the file's own units, which Sampo3D's geometry core
// then makes printable.
// User-facing words live in the app; this package reports values and enums.
let package = Package(
    name: "CaptureKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "CaptureKit", targets: ["CaptureKit"])],
    dependencies: [
        // The same Sampo3D release the app and ModelViewer link (forge D-52).
        .package(url: "https://github.com/h3ckman/sampo-3d", .upToNextMinor(from: "0.6.0")),
    ],
    targets: [
        .target(name: "CaptureKit", dependencies: [.product(name: "Sampo3DFormats", package: "sampo-3d"),
                                                   .product(name: "Sampo3DGeometry", package: "sampo-3d")]),
        .testTarget(name: "CaptureKitTests", dependencies: ["CaptureKit", .product(name: "Sampo3DFormats", package: "sampo-3d"),
                                                            .product(name: "Sampo3DGeometry", package: "sampo-3d")]),
    ],
    swiftLanguageModes: [.v6]
)
