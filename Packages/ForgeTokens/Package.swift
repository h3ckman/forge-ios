// swift-tools-version: 6.0
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Portable package (D-29): the standard library only, no third-party dependencies,
// buildable on Linux. The values in ForgeTokens are generated from forge's design/tokens by
// forge-tokens: `swift run --package-path Packages/ForgeTokens forge-tokens`.
let package = Package(
    name: "ForgeTokens",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "ForgeTokens", targets: ["ForgeTokens"]),
        .executable(name: "forge-tokens", targets: ["forge-tokens"]),
    ],
    targets: [
        .target(name: "ForgeTokens"),
        .target(name: "TokenGeneration"),
        .executableTarget(name: "forge-tokens", dependencies: ["TokenGeneration"]),
        .testTarget(name: "ForgeTokensTests", dependencies: ["ForgeTokens", "TokenGeneration"]),
    ],
    swiftLanguageModes: [.v6]
)
