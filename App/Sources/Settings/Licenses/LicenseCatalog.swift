// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import Foundation
import Sampo3DGeometry

/// Everything Settings › Licenses shows: the app's own license, the rows of its `third-party.json`,
/// and what the packages it links carry, each with its text.
struct LicenseCatalog: Sendable {
    /// A package whose notices couldn't be read.
    struct Failure: Sendable {
        let origin: LicenseNotice.Origin
        let package: String
        let message: String
    }

    let notices: [LicenseNotice]
    let failures: [Failure]
    /// What only the tests use: named, and not in the app.
    let testData: [ThirdPartyList.Component]

    init(list: ThirdPartyList, packages: [LicensePackage], source: BuildSource) throws {
        var notices = [LicenseNotice(id: .init(origin: .thingforge, component: "thingforge"), group: .thingforge, name: "Thingforge",
                                     version: source.version, license: LicenseTexts.File.agpl.license, source: source.url,
                                     text: try LicenseTexts.read(.agpl))]
        // Everything third-party in this repo itself is there for the on-device model.
        for row in list.components where row.use == .shipped || row.use == .downloaded {
            notices.append(LicenseNotice(id: .init(origin: .thingforge, component: row.id),
                                         group: row.isInsideLlama ? .aiLibraries : .onDeviceAI, name: row.name,
                                         version: row.version, license: row.license, source: row.source,
                                         text: try LocalModelNotices.text(for: row.id)))
        }
        var failures: [Failure] = []
        for package in packages {
            guard let include = list.includes.first(where: { $0.name == package.identity }) else {
                throw LicenseError.missingPackage(package.identity)
            }
            notices.append(LicenseNotice(id: .init(origin: package.origin, component: package.identity),
                                         group: package.name == .slicerKit ? .slicing : .library3D, name: package.name.rawValue,
                                         version: include.version, license: LicenseTexts.File.mpl.license,
                                         source: package.repo.appending(path: "releases/tag/\(include.version)"),
                                         text: try LicenseTexts.read(.mpl)))
            do {
                notices += try Self.read(package)
            } catch {
                failures.append(Failure(origin: package.origin, package: package.name.rawValue, message: Self.message(for: error)))
            }
        }
        self.notices = notices
        self.failures = failures
        testData = list.components.filter { $0.use == .test }
    }

    /// The error's own words. A package's error may have only a `description`, which
    /// `localizedDescription` replaces with a sentence that says nothing; the system's errors
    /// describe themselves for a log, so those keep `localizedDescription`.
    private static func message(for error: any Error) -> String {
        let isTheSystems = error is any CustomNSError || type(of: error) is NSError.Type
        guard !(error is any LocalizedError), !isTheSystems, let described = error as? any CustomStringConvertible else {
            return error.localizedDescription
        }
        return described.description
    }

    private static func read(_ package: LicensePackage) throws -> [LicenseNotice] {
        let notices = try package.notices()
        guard !notices.isEmpty else { throw LicenseError.noNotices }
        return try notices.map { notice in
            guard notice.text.contains(where: { !$0.isWhitespace }) else { throw LicenseError.missingText(notice.name) }
            return LicenseNotice(id: .init(origin: package.origin, component: notice.id), group: group(of: notice, in: package.name),
                                 name: notice.name, version: notice.version, license: notice.license, source: notice.source,
                                 text: notice.text)
        }
    }

    private static let fontIDs = Set(Generators.fonts.filter(\.isBundled).map(\.id))

    private static func group(of notice: PackageNotice, in package: LicensePackage.Name) -> LicenseGroup {
        switch package {
        case .slicerKit:
            switch notice.id {
            case "orcacore", "prusacore": .slicing
            case let id where id.hasPrefix("prusa-"): .prusaSlicerLibraries
            default: .orcaSlicerLibraries
            }
        case .sampo3D: fontIDs.contains(notice.id) ? .fonts : .rustLibraries
        }
    }

    func notices(in group: LicenseGroup) -> [LicenseNotice] { notices.filter { $0.group == group } }

    /// The notices whose name or license holds the words, in any case. Spaces around them don't
    /// count: the keyboard's suggestions add one. No words match everything.
    func notices(matching query: String) -> [LicenseNotice] {
        let words = query.trimmingCharacters(in: .whitespaces)
        guard !words.isEmpty else { return notices }
        return notices.filter { $0.name.localizedStandardContains(words) || $0.license.localizedStandardContains(words) }
    }

    func notice(_ id: LicenseNotice.ID) -> LicenseNotice? { notices.first { $0.id == id } }
}
