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
        // Deprecations fail the build (forge D-63, docs/conventions/ui.md rule 13), so a new SDK's show up at once.
        .target(name: "ForgeUI", dependencies: ["ForgeTokens"], resources: [.process("Resources")],
                swiftSettings: [.treatWarning("DeprecatedDeclaration", as: .error)]),
        .testTarget(name: "ForgeUITests", dependencies: ["ForgeUI"]),
    ]
)
