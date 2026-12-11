// swift-tools-version: 6.2
// SPDX-License-Identifier: AGPL-3.0-only
import PackageDescription

// Apple-only (D-35): what the app and its widget extension share for the print Live
// Activity. The content state is also the payload a hub or relay would push (forge D-13),
// described in spec/print-activity-state.schema.json.
let package = Package(
    name: "LiveActivityShared",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "LiveActivityShared", targets: ["LiveActivityShared"])],
    dependencies: [.package(path: "../ForgeUI")],
    targets: [
        .target(name: "LiveActivityShared", dependencies: ["ForgeUI"], resources: [.process("Resources")]),
        .testTarget(name: "LiveActivitySharedTests", dependencies: ["LiveActivityShared"]),
    ],
    swiftLanguageModes: [.v6]
)
