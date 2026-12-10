// swift-tools-version: 6.0
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

let package = Package(
    name: "ForgeUI",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "ForgeUI", targets: ["ForgeUI"])],
    targets: [
        .target(name: "ForgeUI"),
        .testTarget(name: "ForgeUITests", dependencies: ["ForgeUI"]),
    ]
)
