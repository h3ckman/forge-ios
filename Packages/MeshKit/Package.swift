// swift-tools-version: 6.2
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Portable package (D-29): Foundation only, no third-party code, built and tested on Linux.
// Turns a reconstructed scan into a printable mesh (forge docs/scanning.md, D-08): units and
// axes, repair to watertight, a plane cut for a flat base, uniform scale, decimation, STL and
// 3MF, every step a recorded operation that can be replayed. Written from scratch (D-23).
let package = Package(
    name: "MeshKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MeshKit", targets: ["MeshKit"])],
    targets: [
        .target(name: "MeshKit"),
        .testTarget(name: "MeshKitTests", dependencies: ["MeshKit"]),
    ],
    swiftLanguageModes: [.v6]
)
