// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DGeometry
import Sampo3DLicenses

/// A notice as SlicerKit and Sampo3D hand it over; both packages' `Notice` types have this shape.
struct PackageNotice: Sendable {
    /// The id of its row in the package's `third-party.json`.
    let id: String
    let name: String
    let version: String
    let license: String
    let source: URL
    let text: String
}

/// One of our packages that carries third-party things, and how to read their notices.
struct LicensePackage: Sendable {
    enum Name: String { case slicerKit = "SlicerKit", sampo3D = "Sampo3D" }

    let name: Name
    let notices: @Sendable () throws -> [PackageNotice]

    init(_ name: Name, notices: @escaping @Sendable () throws -> [PackageNotice]) {
        self.name = name
        self.notices = notices
    }

    /// The package's identity in `Package.resolved`, which its include is named by.
    var identity: String {
        switch name {
        case .slicerKit: "slicerkit"
        case .sampo3D: "sampo-3d"
        }
    }

    var repo: URL {
        switch name {
        case .slicerKit: URL(string: "https://github.com/h3ckman/SlicerKit")!
        case .sampo3D: URL(string: "https://github.com/h3ckman/sampo-3d")!
        }
    }

    var origin: LicenseNotice.Origin {
        switch name {
        case .slicerKit: .slicerKit
        case .sampo3D: .sampo3D
        }
    }

    /// The packages the app links. Each call reads every text from the app's bundle.
    static let linked = [
        LicensePackage(.slicerKit) { try SlicerEngines.notices() },
        LicensePackage(.sampo3D) {
            // A font's notice has only its family's name; the generators' list tells its weights apart.
            let fonts = Dictionary(uniqueKeysWithValues: Generators.fonts.map { ($0.id, $0.name) })
            return try Sampo3DLicenses.notices().map {
                PackageNotice(id: $0.id, name: fonts[$0.id] ?? $0.name, version: $0.version, license: $0.license, source: $0.source, text: $0.text)
            }
        },
    ]
}
