// swift-tools-version: 6.2
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Portable package (D-29): Foundation and Swift concurrency only, no third-party code, built
// and tested on Linux. The catalogue behind Discover and Search (forge D-33): one normalized
// item whatever site it comes from, providers with capabilities, a federating search, and a
// metadata-only cache. Content/ is a copy of forge `catalog/` (sync-catalog.py). Site providers
// (MyMiniFactory, Thingiverse) use the person's own sign-in (forge D-59); `CatalogKitApple` adds
// the Keychain and the web sign-in sheet, and compiles to nothing elsewhere.
let package = Package(
    name: "CatalogKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "CatalogKit", targets: ["CatalogKit"]),
        .library(name: "CatalogKitApple", targets: ["CatalogKitApple"]),
    ],
    targets: [
        .target(name: "CatalogKit", resources: [.copy("Content")]),
        .target(name: "CatalogKitApple", dependencies: ["CatalogKit"]),
        .testTarget(name: "CatalogKitTests", dependencies: ["CatalogKit", "CatalogKitApple"], resources: [.copy("Fixtures")]),
    ],
    swiftLanguageModes: [.v6]
)
