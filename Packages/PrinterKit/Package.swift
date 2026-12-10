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
        .executable(name: "pk-probe", targets: ["pk-probe"]),
    ],
    targets: [
        .target(name: "PrinterKit"),
        .executableTarget(name: "pk-probe", dependencies: ["PrinterKit"]),
        .testTarget(
            name: "PrinterKitTests",
            dependencies: ["PrinterKit"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
