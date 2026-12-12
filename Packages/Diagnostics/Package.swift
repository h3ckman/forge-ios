// swift-tools-version: 6.2
// SPDX-License-Identifier: MPL-2.0
import PackageDescription

// Problem reports (forge D-60): MetricKit's crash, hang, CPU, disk-write and launch diagnostics
// and its daily metrics, decoded into our own value types, kept on the device with the app's
// context, and sent only when the person chooses. No dependencies. Everything but the
// MetricKit subscriber, the signposts and the Mach-O reader is Foundation only, so the decoding,
// signatures, retention and summaries are also built and tested on Linux in CI.
let package = Package(
    name: "Diagnostics",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "Diagnostics", targets: ["Diagnostics"])],
    targets: [
        .target(name: "Diagnostics"),
        .testTarget(name: "DiagnosticsTests", dependencies: ["Diagnostics"], resources: [.copy("Fixtures")]),
    ],
    swiftLanguageModes: [.v6]
)
