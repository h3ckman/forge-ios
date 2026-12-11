// swift-tools-version: 6.2
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

let package = Package(
    name: "ForgeUI",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "ForgeUI", targets: ["ForgeUI"])],
    dependencies: [.package(path: "../ForgeTokens")],
    targets: [
        .target(name: "ForgeUI", dependencies: ["ForgeTokens"], exclude: ["Content/SOURCE"],
                resources: [.process("Resources"), .copy("Content/AppGuides")]),
        .testTarget(name: "ForgeUITests", dependencies: ["ForgeUI"], resources: [.copy("Fixtures")]),
    ]
)
