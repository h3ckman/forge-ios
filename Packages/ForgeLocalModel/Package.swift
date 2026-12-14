// swift-tools-version: 6.4
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Forge's own on-device model (forge D-51): one small, permissively licensed model run by
// llama.cpp with Metal, grammar-constrained to each instruction set's output, downloaded on
// demand. Apple-only (Metal, Background Assets); the grammar and the tool loop it uses are
// in ForgeAI, portable, so Android runs the same model file the same way.
//
// llama.cpp comes as an XCFramework (llama.cpp's Apple guidance), built from a pinned tag
// with llama.cpp's own build-xcframework.sh for iOS, the iOS Simulator and macOS, and
// served from Forge's GitHub release: upstream's release zip has no simulator slice.
// Version, licence and how to rebuild: /third_party/llama.cpp.
let llamaRelease = "b13146"

let package = Package(
    name: "ForgeLocalModel",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ForgeLocalModel", targets: ["ForgeLocalModel"]),
        .executable(name: "forge-local-eval", targets: ["forge-local-eval"]),
    ],
    dependencies: [.package(path: "../ForgeAI")],
    targets: [
        .binaryTarget(
            name: "llama",
            url: "https://github.com/h3ckman/forge-ios/releases/download/llama-\(llamaRelease)/llama-\(llamaRelease)-forge.xcframework.zip",
            checksum: "f93d2491fa3c93b728b15ab94edbf9c3feae231113b3c97dcd0e424f39e5d97c"
        ),
        .target(name: "ForgeLocalModel", dependencies: [.product(name: "ForgeAI", package: "ForgeAI"), "llama"], resources: [.copy("Notices")]),
        .executableTarget(name: "forge-local-eval", dependencies: ["ForgeLocalModel", .product(name: "ForgeAI", package: "ForgeAI")]),
        .testTarget(name: "ForgeLocalModelTests", dependencies: ["ForgeLocalModel", .product(name: "ForgeAI", package: "ForgeAI")]),
    ],
    swiftLanguageModes: [.v6]
)

