// swift-tools-version: 6.2
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Portable package (D-29): Foundation and Swift concurrency only, no third-party code, built
// and tested on Linux. The catalogue behind Discover and Search (forge D-33): one normalized
// item whatever site it comes from, providers with capabilities, a federating search, and a
// metadata-only cache. Content/ is a copy of forge `catalog/` (sync-catalog.py).
let package = Package(
    name: "CatalogKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "CatalogKit", targets: ["CatalogKit"])],
    targets: [
        .target(name: "CatalogKit", resources: [.copy("Content")]),
        .testTarget(name: "CatalogKitTests", dependencies: ["CatalogKit"]),
    ],
    swiftLanguageModes: [.v6]
)
