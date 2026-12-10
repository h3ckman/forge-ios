// swift-tools-version: 6.4
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Portable package (D-29): Foundation only, no third-party dependencies, buildable on Linux.
let package = Package(
    name: "ProjectFormat",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ProjectFormat", targets: ["ProjectFormat"]),
    ],
    targets: [
        .target(name: "ProjectFormat"),
        .testTarget(name: "ProjectFormatTests", dependencies: ["ProjectFormat"]),
    ],
    swiftLanguageModes: [.v6]
)
