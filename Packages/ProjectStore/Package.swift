// swift-tools-version: 6.4
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

// Apple-only (D-29): where the projects folder is, access to it, and reading it.
// The folder format itself is ProjectFormat (portable).
let package = Package(
    name: "ProjectStore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ProjectStore", targets: ["ProjectStore"]),
    ],
    dependencies: [
        .package(path: "../ProjectFormat"),
    ],
    targets: [
        .target(name: "ProjectStore", dependencies: ["ProjectFormat"]),
        .testTarget(name: "ProjectStoreTests", dependencies: ["ProjectStore"]),
    ],
    swiftLanguageModes: [.v6]
)
