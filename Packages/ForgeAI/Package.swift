// swift-tools-version: 6.4
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// The AI layer (forge D-51): instruction sets as data, the AIProvider protocol, the Claude
// provider, evals. `ForgeAI` is portable (D-29: Foundation only, builds on Linux) so Android
// can reuse the format and checks; `ForgeAIApple` adds the on-device provider (Foundation
// Models) and the Keychain, and compiles to nothing elsewhere.
let package = Package(
    name: "ForgeAI",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ForgeAI", targets: ["ForgeAI"]),
        .library(name: "ForgeAIApple", targets: ["ForgeAIApple"]),
        .executable(name: "forge-ai-eval", targets: ["forge-ai-eval"]),
    ],
    targets: [
        .target(name: "ForgeAI", resources: [.copy("Content")]),
        .target(name: "ForgeAIApple", dependencies: ["ForgeAI"]),
        .executableTarget(name: "forge-ai-eval", dependencies: ["ForgeAI", .target(name: "ForgeAIApple", condition: .when(platforms: [.macOS, .iOS, .visionOS]))]),
        .testTarget(name: "ForgeAITests", dependencies: ["ForgeAI", .target(name: "ForgeAIApple", condition: .when(platforms: [.macOS, .iOS, .visionOS]))]),
    ],
    swiftLanguageModes: [.v6]
)
