// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import Foundation

extension LicenseCatalog {
    /// The app's own rows, with made-up versions and notices in place of the packages'.
    static let sampleData = sample { rustLibraries + fonts }
    /// The same, where Sampo3D's notices can't be read.
    static let sampleDataWithAFailure = sample { throw UnreadableNotices() }

    /// Like Sampo3D's own error: it has a description, and no words made for people.
    private struct UnreadableNotices: Error, CustomStringConvertible {
        let description = "notices.json has no text for sample-math (MIT)"
    }

    private static func sample(sampo3D: @escaping @Sendable () throws -> [PackageNotice]) -> LicenseCatalog {
        do {
            let list = try ThirdPartyList.bundled()
            let includes = list.includes.map { ThirdPartyList.Include(name: $0.name, version: "1.0.0", pin: $0.pin, list: nil, notice: nil) }
            return try LicenseCatalog(list: ThirdPartyList(components: list.components, includes: includes),
                                      packages: [LicensePackage(.slicerKit) { engine }, LicensePackage(.sampo3D, notices: sampo3D)],
                                      source: BuildSource(tag: "ios-v1.0.0"))
        } catch {
            fatalError("The app's own license rows can't be read: \(error)")
        }
    }

    private static let engine = [
        notice("orcacore", "Sample Slicer", "2.0.0", "AGPL-3.0-only"),
        notice("sample-mesh", "Sample Mesh", "1.4.2", "MPL-2.0"),
        notice("sample-solver", "Sample Solver", "0123456789012345678901234567890123456789", "LGPL-2.1-or-later AND MIT"),
        notice("prusacore", "Second Sample Slicer", "3.0.0", "AGPL-3.0-only"),
        notice("prusa-sample-mesh", "Sample Mesh", "1.5.0", "MPL-2.0"),
    ]
    private static let rustLibraries = [
        notice("crate:sample-bytes@1.2.0", "sample-bytes", "1.2.0", "MIT"),
        notice("crate:sample-bytes@2.0.1", "sample-bytes", "2.0.1", "MIT"),
        notice("crate:sample-math@0.9.3", "sample-math", "0.9.3", "Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT"),
        notice("crate:sample-text@4.1.0", "sample-text", "4.1.0", "(MIT OR Apache-2.0) AND Unicode-3.0"),
    ]
    /// Ids of real fonts, since the catalog tells a font by Sampo3D's own list.
    private static let fonts = [
        notice("inter-bold", "Sample Sans", "1.0", "OFL-1.1"),
        notice("yellowtail", "Sample Script", "1.0", "Apache-2.0"),
    ]

    private static func notice(_ id: String, _ name: String, _ version: String, _ license: String) -> PackageNotice {
        PackageNotice(id: id, name: name, version: version, license: license, source: URL(string: "https://example.com/\(id)")!, text: """
            Sample License

            Copyright (c) 2026 The Sample Authors

            This is made-up text that stands in for a license, wrapped the way license
            files wrap their lines, so the page can be drawn without a real one.

            1. A numbered paragraph, long enough to run over more than one line on a phone
               and still read as one paragraph.
            """)
    }
}
#endif
