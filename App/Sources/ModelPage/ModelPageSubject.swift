// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import ProjectFormat

/// What a model's page shows, read from its route: a catalog's model with its source, license,
/// facts, files and links, or a Library file with its name, size, date and place. A plain value,
/// so the page's parts and the media's fallback take it without the stores.
struct ModelPageSubject {
    /// A Library file's facts, in place of a catalog's.
    struct FileFacts: Equatable {
        var kind: String
        var bytes: Int64?
        var modified: Date?
        /// Where it is, as Files names it ("iCloud Drive › Thingforge").
        var location: String?
        var isInCloudOnly: Bool
    }

    let route: ModelPageRoute
    let title: String
    let creator: CatalogCreator?
    /// The catalog source it came from, for a catalog's model.
    let source: CatalogSource?
    let license: CatalogLicense?
    /// Its size: for an Original, at the sizes chosen on the page.
    let size: Dimensions?
    let fileFacts: FileFacts?

    var item: CatalogItem? {
        if case .catalog(let item) = route { return item }
        return nil
    }

    var file: ProjectFile? {
        if case .file(let file) = route { return file }
        return nil
    }

    /// Stable across launches: the seed of the art drawn when there's no picture.
    var key: String {
        switch route {
        case .catalog(let item): item.id.description
        case .file(let file): file.url.standardizedFileURL.path
        }
    }

    var flags: Set<CatalogItem.Flag> { item?.flags ?? [] }
    var files: [CatalogFile] { item?.files ?? [] }
    var links: [CatalogLink] { item?.links ?? [] }
    var categories: [String] { item?.categories ?? [] }
    var isSite: Bool { source?.kind == .site }

    /// A web page for the model, when it has one (a project's `pageURL` is its folder).
    var webPage: URL? { item?.pageURL.flatMap { $0.isFileURL ? nil : $0 } }

    /// Files shows Library's in place, so a catalog's archive or several files get a card of
    /// their own and one file doesn't.
    var listsFiles: Bool { files.count > 1 || files.contains(where: \.isArchive) }

    /// `builtSize` is an Original's size at the sizes chosen, when it has been built.
    init(item: CatalogItem, source: CatalogSource?, builtSize: Dimensions? = nil) {
        route = .catalog(item)
        title = item.title
        creator = item.creator
        self.source = source
        license = item.license
        size = builtSize ?? item.printSize
        fileFacts = nil
    }

    init(file: ProjectFile, location: String?) {
        route = .file(file)
        title = file.url.deletingPathExtension().lastPathComponent
        creator = nil
        source = nil
        license = nil
        size = nil
        fileFacts = FileFacts(kind: file.url.pathExtension.uppercased(), bytes: file.size, modified: file.modified,
                              location: location, isInCloudOnly: file.isInCloudOnly)
    }
}
