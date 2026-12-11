// swift-tools-version: 6.0
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

let package = Package(
    name: "ForgeUI",
    defaultLocalization: "en",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "ForgeUI", targets: ["ForgeUI"])],
    dependencies: [.package(path: "../ForgeTokens")],
    targets: [
        .target(name: "ForgeUI", dependencies: ["ForgeTokens"], resources: [.process("Resources")]),
        .testTarget(name: "ForgeUITests", dependencies: ["ForgeUI"]),
    ]
)
