// swift-tools-version: 6.4
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Portable package (D-29): Foundation and Swift concurrency only, no third-party
// dependencies, buildable on Linux. CryptoKit is used only where it exists.
let package = Package(
    name: "PrinterKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PrinterKit", targets: ["PrinterKit"]),
        // The printer conformance kit: recorded-session replay and the shared checks
        // every connector passes (forge D-39). For tests only.
        .library(name: "PrinterKitConformance", targets: ["PrinterKitConformance"]),
        .executable(name: "pk-probe", targets: ["pk-probe"]),
    ],
    targets: [
        .target(
            name: "PrinterKit",
            exclude: ["Moonraker/README.md", "OctoPrint/README.md", "Export/README.md"]
        ),
        .target(name: "PrinterKitConformance", dependencies: ["PrinterKit"]),
        .executableTarget(name: "pk-probe", dependencies: ["PrinterKit"]),
        .testTarget(
            name: "PrinterKitTests",
            dependencies: ["PrinterKit", "PrinterKitConformance"],
            resources: [.copy("Fixtures"), .copy("Sessions")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
