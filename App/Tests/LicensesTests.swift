// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import Foundation
import MachO
import SlicerKitPrusa
import Testing
@testable import Forge

/// Settings › Licenses (forge-ios#436): the app's list (`third-party.json`), what the packages it
/// pins carry, and the texts, all from the app's own bundle.
@Suite("Licenses") struct LicensesTests {
    private struct Resolved: Decodable {
        struct Pin: Decodable {
            struct State: Decodable { let version: String? }
            let identity: String
            let state: State
        }
        let pins: [Pin]
    }

    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func file(_ path: String) throws -> Data { try Data(contentsOf: root.appending(path: path)) }
    private static func list() throws -> ThirdPartyList { try ThirdPartyList(data: file("third-party.json")) }

    // MARK: The list

    @Test func theAppCarriesTheReposList() throws {
        let bundled = try #require(Bundle.main.url(forResource: "third-party", withExtension: "json"))
        #expect(try Data(contentsOf: bundled) == Self.file("third-party.json"))
    }

    @Test func aListFromALaterFormatIsRefused() {
        #expect(throws: LicenseError.unknownListVersion(2)) {
            try ThirdPartyList(data: Data(#"{"version": 2, "somethingNew": []}"#.utf8))
        }
    }

    /// Every package the app pins is an include, at the version it's pinned at, linking that release.
    @Test func includesNameTheReleasesThePinsName() throws {
        let includes = try Self.list().includes
        #expect(!includes.isEmpty)
        for include in includes {
            let pins = try JSONDecoder().decode(Resolved.self, from: Self.file(include.pin)).pins
            #expect(Set(pins.map(\.identity)) == Set(includes.map { $0.name.lowercased() }), "\(include.pin)")
            let pin = try #require(pins.first { $0.identity == include.name.lowercased() }, "\(include.name) isn't in \(include.pin)")
            #expect(pin.state.version == include.version, "\(include.name): move the include in third-party.json with the pin")
            #expect(try #require(include.list ?? include.notice).pathComponents.contains(include.version), "\(include.name)'s link")
        }
    }

    /// The on-device AI rows say what the code runs: the llama.cpp that's linked, the model that's downloaded.
    @Test func theOnDeviceRowsMatchWhatRuns() throws {
        let rows = try Self.list().components
        let llama = try #require(rows.first { $0.id == "llama-cpp" })
        let pinned = try #require(String(data: Self.file("third_party/llama.cpp/VERSION"), encoding: .utf8))
        #expect(pinned.contains("LLAMA_TAG=\(llama.version)\n"))
        let model = try #require(rows.first { $0.id == "qwen3-5-2b" })
        #expect(model.use == .downloaded)
        #expect(model.version == LocalModel.forge.id)
        #expect(model.name == LocalModel.forge.name)
        #expect(model.license == LocalModel.forge.licence)
        #expect(model.source == LocalModel.forge.source)
    }

    /// The framework SwiftPM links is the release `VERSION` names, and llama.cpp's row links that tag.
    @Test func theEngineThatIsLinkedIsTheOneTheListDescribes() throws {
        let pinned = try #require(String(data: Self.file("third_party/llama.cpp/VERSION"), encoding: .utf8))
        let tag = String(try #require(pinned.firstMatch(of: /LLAMA_TAG=(\S+)/)).1)
        let address = String(try #require(pinned.firstMatch(of: /LLAMA_URL=(\S+)/)).1)
        let package = try #require(String(data: Self.file("Packages/ForgeLocalModel/Package.swift"), encoding: .utf8))
        let release = String(try #require(package.firstMatch(of: /let llamaRelease = "([^"]+)"/)).1)
        let linked = String(try #require(package.firstMatch(of: /url: "([^"]+)"/)).1)
        #expect(release == tag)
        #expect(linked.replacing(#"\(llamaRelease)"#, with: release) == address)
        let row = try #require(try Self.list().components.first { $0.id == "llama-cpp" })
        #expect(row.source.absoluteString == "https://github.com/ggml-org/llama.cpp/tree/\(tag)")
    }

    /// The linked engine has none of llama.cpp's picture and sound part, whose borrowed code has no rows.
    @Test func theEngineLeavesOutPicturesAndSound() throws {
        let path = try #require((0..<_dyld_image_count()).lazy.compactMap { _dyld_get_image_name($0) }.map { String(cString: $0) }
            .first { $0.hasSuffix("/llama.framework/llama") }, "llama.framework isn't loaded")
        // RTLD_FIRST: without it, dlsym also searches the libraries llama links.
        let engine = try #require(dlopen(path, RTLD_NOLOAD | RTLD_FIRST))
        defer { dlclose(engine) }
        #expect(dlsym(engine, "llama_model_load_from_file") != nil)
        #expect(dlsym(engine, "mtmd_init_from_file") == nil)
        #expect(dlsym(engine, "XXH3_64bits") == nil)
    }

    /// What llama.cpp carries inside it, by id, with words only that thing's own text has.
    private static let insideLlama = [
        "llamafile": "Copyright 2024 Mozilla Foundation",
        "yarn": "Copyright (c) 2023 Jeffrey Quesnelle and Bowen Peng",
        "ggllm-cpp": "Copyright (c) 2023 https://github.com/cmp-nct",
        "arm-optimized-routines": "Copyright (c) 1999-2022, Arm Limited.",
        "fp16": "Copyright (c) 2017 Georgia Institute of Technology",
        "deepseek": "Copyright (c) 2023 DeepSeek",
        "transformers": "Copyright 2018- The Hugging Face team.",
        "unicode-data": "Copyright © 1991-2026 Unicode, Inc.",
        "plamo-2": "Copyright 2025 Preferred Elements, Inc.",
        "darts-clone": "Copyright (c) 2008-2011, Susumu Yata",
        "guided-diffusion": "Copyright (c) 2021 OpenAI",
        // The plain Apache license, which names no holder: this can't tell the three apart.
        "carbon": "Version 2.0, January 2004",
        "sentencepiece": "Version 2.0, January 2004",
        "huggingface-tokenizers": "Version 2.0, January 2004",
    ]

    @Test func whatLlamaCarriesHasItsRowsAndTexts() throws {
        let inside = try Self.catalog().notices(in: .aiLibraries)
        #expect(Set(inside.map(\.id.component)) == Set(Self.insideLlama.keys))
        for notice in inside {
            #expect(notice.text.contains(try #require(Self.insideLlama[notice.id.component])), "\(notice.name)")
        }
        #expect(try Self.catalog().notices(in: .onDeviceAI).map(\.name) == ["llama.cpp", "Qwen3.5 2B"])
    }

    /// Pillow's license isn't one the list can name, so its notice is at the end of llama.cpp's own text.
    @Test func llamasTextEndsWithPillowsNotice() throws {
        let text = try #require(try Self.catalog().notices(in: .onDeviceAI).first { $0.name == "llama.cpp" }).text
        #expect(text.hasPrefix("MIT License"))
        let pillow = try #require(text.range(of: "Pillow is the friendly PIL fork."))
        #expect(text[pillow.upperBound...].contains("Copyright © 2010 by Jeffrey 'Alex' Clark and contributors"))
        #expect(text.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("PERFORMANCE OF THIS SOFTWARE."))
    }

    /// Moving llama.cpp fails this until someone has looked at what it carries again
    /// (`third_party/llama.cpp/README.md`, "Updating").
    @Test func whatIsInsideLlamaNamesTheCommitThatIsBuilt() throws {
        let pinned = try #require(String(data: Self.file("third_party/llama.cpp/VERSION"), encoding: .utf8))
        let commit = String(try #require(pinned.firstMatch(of: /LLAMA_COMMIT=([0-9a-f]{40})\n/)).1)
        let inside = try Self.list().components.filter {
            $0.id != "llama-cpp" && ($0.version.contains("llama.cpp") || $0.source.path().contains("llama.cpp"))
        }
        #expect(inside.count == Self.insideLlama.count)
        for row in inside {
            #expect(row.version == "ggml-org/llama.cpp@\(commit)", "\(row.id)")
            #expect(row.source.absoluteString.contains(#/^https://github\.com/ggml-org/llama\.cpp/(blob|tree)/[0-9a-f]{40}/./#), "\(row.id)")
            #expect(row.source.pathComponents.contains(commit), "\(row.id)")
        }
    }

    // MARK: The texts

    @Test(arguments: [(LicenseTexts.File.agpl, "LICENSE"), (.mpl, "Packages/ForgeLocalModel/LICENSE")])
    func theBundledTextsAreTheReposOwn(_ text: LicenseTexts.File, _ path: String) throws {
        #expect(try LicenseTexts.read(text) == String(data: Self.file(path), encoding: .utf8))
    }

    /// A row's text is the file its `licenseFile` names.
    @Test func eachShippedRowHasItsText() throws {
        for row in try Self.list().components where row.use == .shipped || row.use == .downloaded {
            let file = try #require(row.licenseFile, "\(row.id) names no licenseFile")
            #expect(try LocalModelNotices.text(for: row.id) == String(data: Self.file(file), encoding: .utf8), "\(row.id)")
        }
    }

    // MARK: The catalog

    private static func catalog(slicerKit: @escaping @Sendable () throws -> [PackageNotice] = { [orca, boost] },
                                sampo3D: @escaping @Sendable () throws -> [PackageNotice] = { [wgpu, yellowtail] }) throws -> LicenseCatalog {
        try LicenseCatalog(list: list(), packages: [LicensePackage(.slicerKit, notices: slicerKit), LicensePackage(.sampo3D, notices: sampo3D)],
                           source: BuildSource(tag: "ios-v1.2.0"))
    }

    private static func notice(_ id: String, _ name: String, _ license: String, text: String = "The text.") -> PackageNotice {
        PackageNotice(id: id, name: name, version: "1.0.0", license: license, source: URL(string: "https://example.com/\(name)")!, text: text)
    }
    private static let orca = notice("orcacore", "OrcaCore", "AGPL-3.0-only")
    private static let boost = notice("boost", "Boost", "BSL-1.0")
    private static let wgpu = notice("crate:wgpu@1.0.0", "wgpu", "MIT OR Apache-2.0")
    private static let yellowtail = notice("yellowtail", "Yellowtail", "Apache-2.0")

    @Test func everyRowHasATextAndEveryNoticeARow() throws {
        let catalog = try Self.catalog()
        #expect(catalog.failures.isEmpty)
        #expect(catalog.notices.allSatisfy { !$0.text.isEmpty })
        #expect(Set(catalog.notices.map(\.id)).count == catalog.notices.count)
        let ids = Set(catalog.notices.map(\.id))
        for row in try Self.list().components where row.use == .shipped || row.use == .downloaded {
            #expect(ids.contains(.init(origin: .thingforge, component: row.id)), "\(row.id)")
        }
        for notice in [Self.orca, Self.boost] { #expect(ids.contains(.init(origin: .slicerKit, component: notice.id))) }
        for notice in [Self.wgpu, Self.yellowtail] { #expect(ids.contains(.init(origin: .sampo3D, component: notice.id))) }
    }

    @Test func noticesAreGroupedByWhatTheyDo() throws {
        let catalog = try Self.catalog()
        #expect(catalog.notices(in: .slicing).map(\.name) == ["SlicerKit", "OrcaCore"])
        #expect(catalog.notices(in: .orcaSlicerLibraries).map(\.name) == ["Boost"])
        #expect(catalog.notices(in: .library3D).map(\.name) == ["Sampo3D"])
        #expect(catalog.notices(in: .rustLibraries).map(\.name) == ["wgpu"])
        #expect(catalog.notices(in: .fonts).map(\.name) == ["Yellowtail"])
        #expect(catalog.testData.map(\.id) == ["meter-fixtures"])
    }

    /// The app's own text comes from its tag, and each package's row from the release it's pinned at.
    @Test func ourRowsLinkTheReleasesTheAppIsBuiltWith() throws {
        let catalog = try Self.catalog()
        let app = try #require(catalog.notices(in: .thingforge).first)
        #expect(app.license == "AGPL-3.0-only")
        #expect(app.source.absoluteString == "https://github.com/h3ckman/forge-ios/tree/ios-v1.2.0")
        for (group, package) in [(LicenseGroup.slicing, "slicerkit"), (.library3D, "sampo-3d")] {
            let include = try #require(try Self.list().includes.first { $0.name.lowercased() == package })
            let row = try #require(catalog.notices(in: group).first)
            #expect(row.version == include.version)
            #expect(row.source.absoluteString.hasSuffix("/releases/tag/\(include.version)"))
        }
    }

    /// A package whose notices can't be read is named; nothing else goes missing with it.
    @Test func aPackageThatCannotBeReadIsNamed() throws {
        let catalog = try Self.catalog(sampo3D: { throw DescribedError(description: "notices.json has no text for wgpu (MIT)") })
        #expect(catalog.failures.map(\.origin) == [.sampo3D])
        #expect(catalog.failures.map(\.package) == ["Sampo3D"])
        #expect(catalog.failures.map(\.message) == ["notices.json has no text for wgpu (MIT)"])
        #expect(catalog.notices(in: .orcaSlicerLibraries).count == 1)
    }

    /// Sampo3D's errors only have a `description`, without a `LocalizedError`'s words.
    private struct DescribedError: Error, CustomStringConvertible { let description: String }

    /// The errors that do have words for people keep them: ours, and the system's.
    @Test func anErrorsWordsForPeopleAreKept() throws {
        let ours = LicenseError.missingText("notices.json")
        #expect(try Self.catalog(sampo3D: { throw ours }).failures.map(\.message) == [ours.errorDescription])
        let system = CocoaError(.fileReadNoSuchFile)
        #expect(try Self.catalog(sampo3D: { throw system }).failures.map(\.message) == [system.localizedDescription])
        let bridged = NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoSuchFileError)
        #expect(try Self.catalog(sampo3D: { throw bridged }).failures.map(\.message) == [bridged.localizedDescription])
    }

    @Test func anEmptyListOrTextIsAFailureNotAnEmptyScreen() throws {
        #expect(try Self.catalog(slicerKit: { [] }).failures.map(\.origin) == [.slicerKit])
        let blank = Self.notice("boost", "Boost", "BSL-1.0", text: " \n")
        #expect(try Self.catalog(slicerKit: { [Self.orca, blank] }).failures.map(\.origin) == [.slicerKit])
    }

    @Test func searchFindsNamesAndLicenses() throws {
        let catalog = try Self.catalog()
        #expect(catalog.notices(matching: "BOOST").map(\.name) == ["Boost"])
        #expect(catalog.notices(matching: "bsl").map(\.name) == ["Boost"])
        #expect(catalog.notices(matching: "nothing here").isEmpty)
    }

    /// The keyboard's suggestions end in a space.
    @Test func searchIgnoresTheSpacesAroundTheWords() throws {
        let catalog = try Self.catalog()
        #expect(catalog.notices(matching: " boost ").map(\.name) == ["Boost"])
        #expect(catalog.notices(matching: "  ").count == catalog.notices.count)
    }

    // MARK: The packages the app links

    /// A package's own `third-party.json`, as far as these tests read it.
    private struct PackageList: Decodable {
        struct Row: Decodable {
            let id: String
            let version: String
            let license: String
            let use: ThirdPartyList.Use
            /// The products that carry it.
            let `in`: [String]?
        }
        let components: [Row]
    }

    /// What PrusaSlicer's notices say where the row in SlicerKit 0.8.0's list names fewer licenses.
    private static let fullerLicenses = [
        "prusa-agg": "BSD-3-Clause OR LicenseRef-AGG",
        "prusa-boost": "BSL-1.0 AND MIT AND Zlib AND LicenseRef-boost-parts",
        "prusa-nanosvg": "Zlib AND MIT AND LicenseRef-AGG",
        "prusa-onetbb": "Apache-2.0 AND BSD-3-Clause AND MIT AND GPL-3.0-only WITH GCC-exception-3.1",
    ]

    /// Every third-party thing a package ships has a notice in the app, as the package's own list
    /// says in the release the app is built with: the list is read from the checkout this build
    /// used, not from the notices. A product the app doesn't link is named here, so a new one counts.
    @Test(arguments: [(LicensePackage.Name.slicerKit, "SlicerKit", ["SlicerKitNative"]),
                      (LicensePackage.Name.sampo3D, "sampo-3d", [String]())])
    func everythingAPackageShipsHasANotice(_ name: LicensePackage.Name, _ checkout: String, _ notLinked: [String]) throws {
        let checkouts = try #require(ProcessInfo.processInfo.environment["SOURCE_PACKAGES_CHECKOUTS"], "the test plan sets it")
        let list = URL(filePath: checkouts).appending(path: "\(checkout)/third-party.json")
        let shipped = try JSONDecoder().decode(PackageList.self, from: Data(contentsOf: list)).components
            .filter { $0.use == .shipped && !Set(notLinked).isSuperset(of: $0.in ?? ["every product"]) }
        #expect(!shipped.isEmpty)
        let package = try #require(LicensePackage.linked.first { $0.name == name })
        let notices = Dictionary(try package.notices().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let missing = shipped.map(\.id).filter { notices[$0] == nil }
        #expect(missing.isEmpty, "\(missing.count) things \(name.rawValue) ships have no notice")
        for row in shipped {
            guard let notice = notices[row.id] else { continue }
            // PrusaSlicer's notice says its own release first, then the core's, which the row has.
            let version = row.id == "prusacore" ? "3.0.0-beta1 (PrusaCore \(row.version))" : row.version
            #expect(notice.version == version, "\(row.id)")
            #expect(notice.license == Self.fullerLicenses[row.id, default: row.license], "\(row.id)")
        }
    }

    /// The notices that came with SlicerKit 0.7.0 (h3ckman/SlicerKit#143): words only that notice
    /// has, and the row whose text has them.
    @Test("The slicer's newer notices are shown", arguments: [
        ("Copyright (c) 2020 MarlinFirmware", "orcacore"),
        ("Copyright (c) 2009-2011 Simen Svale Skogsrud", "orcacore"),
        ("- Klipper, under the GNU General Public License, version 3", "orcacore"),
        ("- QIDI's slicer, under the GNU Affero General Public License, version 3", "orcacore"),
        ("(C) by Sven Forstmann in 2014", "fast-quadric-mesh-simplification"),
        ("Copyright (C) 2012, Tomas Davidovic", "smallvcm"),
        ("Copyright (c) 2014, Jan Winkler", "rgb-hsv-conversion"),
        ("by Tomas Moller, May 2000", "moller-ray-triangle"),
        ("Copyright (C) 2002-2007 Nikolaus Gebhardt", "irrxml"),
        ("Copyright (c) 2005-2016 Paul Hsieh", "pstdint"),
        ("This code is Copyright 2004-2008 by Paul Hsieh.", "superfasthash"),
        ("Copyright (C) 2016 The Qt Company Ltd.", "assimp"),
        ("Copyright (C) 2004-2008 Rene Nyffenegger", "boost"),
        ("Copyright (c) 2017, Juan Pedro Bolivar Puente", "cereal"),
        ("Copyright (c) 2001  Yuri Boykov", "cgal"),
        ("Copyright 2016 The Draco Authors.", "draco"),
        ("Copyright (C) 2007 Julien Pommier", "eigen"),
        ("the copyright holders and notices of its source files (lib/)", "expat"),
        ("Copyright (C) 1999-2006, MIYASAKA Masaru.", "libjpeg-turbo"),
        ("Copyright 2016 Martin Raiber", "miniz"),
        ("Copyright (c) 2009 Florian Loitsch.", "nlohmann-json"),
        ("Copyright (C) 1997 - 2002, Makoto Matsumoto and Takuji Nishimura", "nlopt"),
        ("Copyright (c) 2001-2004 Unicode, Inc.", "occt"),
        ("Copyright (c) 2005-2021 Intel Corporation", "onetbb"),
        ("Copyright (c) 2002, Industrial Light & Magic", "openvdb"),
    ])
    func theSlicersNewerNoticesAreShown(words: String, row: String) throws {
        let catalog = try LicenseCatalog(list: .bundled(), packages: LicensePackage.linked, source: .current)
        let notice = try #require(catalog.notice(.init(origin: .slicerKit, component: row)), "\(row) isn't listed")
        #expect(notice.text.contains(words))
    }

    /// Every notice SlicerKit hands over for PrusaSlicer is on the page with its own text: also those
    /// SlicerKit's `third-party.json` has no row for yet, and those of a library OrcaSlicer has too.
    @Test func prusaSlicersNoticesAreShownBesideOrcaSlicers() throws {
        let catalog = try LicenseCatalog(list: .bundled(), packages: LicensePackage.linked, source: .current)
        let theirs = try SlicerKitPrusaLicenses.notices()
        let shown = catalog.notices(in: .slicing).filter { $0.name.hasPrefix("Prusa") } + catalog.notices(in: .prusaSlicerLibraries)
        #expect(shown.map(\.name) == theirs.map(\.name))
        #expect(shown.map(\.text) == theirs.map(\.text))
        for library in ["CGAL", "Eigen", "GMP", "libjpeg-turbo", "libpng", "MPFR", "Qhull"] {
            #expect(shown.contains { $0.name == library }, "\(library)")
        }
        #expect(catalog.notices(in: .orcaSlicerLibraries).contains { $0.name == "Boost" })
        #expect(shown.contains { $0.name == "Boost" })
    }

    /// The catalog as the app makes it: nothing fails to read, and each notice has a text and an id of its own.
    @Test func theAppsOwnCatalogIsWhole() throws {
        let catalog = try LicenseCatalog(list: .bundled(), packages: LicensePackage.linked, source: .current)
        #expect(catalog.failures.map(\.message) == [])
        #expect(catalog.notices.allSatisfy { $0.text.contains { !$0.isWhitespace } })
        #expect(Set(catalog.notices.map(\.id)).count == catalog.notices.count)
        for group in LicenseGroup.allCases { #expect(!catalog.notices(in: group).isEmpty, "\(group)") }
        let fonts = catalog.notices(in: .fonts).map(\.name)
        #expect(Set(fonts).count == fonts.count, "two fonts read the same")
        #expect(Set(fonts).isSuperset(of: ["Inter Bold", "Inter Black"]))
    }

    // MARK: Source Code

    @Test func aReleaseBuildLinksItsTag() {
        let source = BuildSource(tag: "ios-v0.1.0")
        #expect(source.tag == "ios-v0.1.0")
        #expect(source.url.absoluteString == "https://github.com/h3ckman/forge-ios/tree/ios-v0.1.0")
    }

    /// The setting is there and empty in every build but the TestFlight job's.
    @Test(arguments: ["", nil] as [String?])
    func aBuildWithoutATagLinksTheRepo(_ tag: String?) {
        let source = BuildSource(tag: tag)
        #expect(source.tag == nil)
        #expect(source.url.absoluteString == "https://github.com/h3ckman/forge-ios")
    }

    @Test func thisBuildSaysItHasNoTag() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "ForgeSourceTag") as? String == "")
        #expect(BuildSource.current.tag == nil)
    }

    /// Only the job that uploads to TestFlight names a tag: the one the release then makes.
    @Test func onlyTheTestFlightJobSetsTheTag() throws {
        let apple = try #require(String(data: Self.file(".github/workflows/apple.yml"), encoding: .utf8))
        let parts = apple.components(separatedBy: "FORGE_SOURCE_TAG=")
        #expect(parts.count == 2)
        #expect(parts.last?.hasPrefix("\"$TAG\"") == true)
        #expect(parts.first?.contains("\n  testflight:\n") == true)
        let release = try #require(String(data: Self.file(".github/workflows/release.yml"), encoding: .utf8))
        #expect(release.contains("      tag: ${{ needs.preflight.outputs.tag }}\n"))
    }
}
