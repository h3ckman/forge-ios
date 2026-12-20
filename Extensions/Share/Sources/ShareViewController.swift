// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectStore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// "Save to Thingforge" from the share sheet: STL, 3MF, OBJ, G-code and USDZ files, links to
/// them, and model pages (Printables, MakerWorld, …). The files are copied into the app group's
/// inbox with where they should go; Thingforge files them into the project when it's next
/// active. The originals stay where they are (D-12).
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let model = ShareModel(items: extensionContext?.inputItems as? [NSExtensionItem] ?? []) { [weak self] cancelled in
            if cancelled {
                self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
            } else {
                self?.extensionContext?.completeRequest(returningItems: nil)
            }
        }
        let host = UIHostingController(rootView: ShareView(model: model))
        // The extension has no asset catalog: UIKit's chrome takes the accent from the tokens.
        host.view.tintColor = UIColor(Color(Tokens.Color.accent))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await model.collect() }
    }
}

/// File types Forge takes from the share sheet, by extension.
enum SharedTypes {
    static let extensions: Set<String> = ["stl", "3mf", "obj", "gcode", "gco", "g", "usdz"]

    static func accepts(_ url: URL) -> Bool { extensions.contains(url.pathExtension.lowercased()) }
}

@MainActor @Observable
final class ShareModel {
    enum Phase: Equatable { case collecting, ready, saving, saved, failed(String) }
    enum Destination: Hashable { case newProject, existing(ProjectChoice) }

    private(set) var phase: Phase = .collecting
    private(set) var files: [ShareRequest.SharedFile] = []
    private(set) var pageURL: URL?
    private(set) var title: String?
    var projectName = ""
    var destination: Destination = .newProject
    let choices: [ProjectChoice]

    private let items: [NSExtensionItem]
    private let inbox = ShareInbox()
    private var folder: URL?
    private let finish: (_ cancelled: Bool) -> Void

    init(items: [NSExtensionItem], finish: @escaping (_ cancelled: Bool) -> Void) {
        self.items = items
        self.finish = finish
        choices = (inbox?.projectChoices() ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var canSave: Bool {
        phase == .ready && (!files.isEmpty || pageURL != nil)
            && (destination != .newProject || !projectName.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    /// Copies or downloads what was shared into a new inbox folder.
    func collect() async {
        guard let inbox else {
            phase = .failed(String(localized: "Thingforge's shared folder isn't available in this build.", table: "Share",
                                    comment: "Share sheet: the app group can't be opened"))
            return
        }
        do {
            let folder = try inbox.newRequestFolder()
            self.folder = folder
            let filesFolder = folder.appendingPathComponent(ShareInbox.filesFolder)
            for item in items {
                if title == nil, let text = item.attributedContentText?.string, !text.isEmpty { title = text }
                for provider in item.attachments ?? [] {
                    try await take(provider, into: filesFolder)
                }
            }
            projectName = title.map { String($0.prefix(60)) }
                ?? files.first.map { ($0.name as NSString).deletingPathExtension }
                ?? pageURL?.host() ?? ""
            phase = files.isEmpty && pageURL == nil
                ? .failed(String(localized: "Thingforge takes STL, 3MF, OBJ, G-code and USDZ files, and links to them.", table: "Share",
                                 comment: "Share sheet: nothing shared is a file or link Thingforge takes"))
                : .ready
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func take(_ provider: NSItemProvider, into folder: URL) async throws {
        if let type = provider.registeredContentTypes.first(where: { type in
            type.conforms(to: .fileURL) == false && (type.preferredFilenameExtension.map { SharedTypes.extensions.contains($0) } ?? false)
        }) {
            let name = try await copyFile(provider, type: type, into: folder)
            files.append(.init(name: name))
        } else if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier),
                  let url = try await provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) as? URL,
                  SharedTypes.accepts(url) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let name = free(url.lastPathComponent, in: folder)
            try FileManager.default.copyItem(at: url, to: folder.appendingPathComponent(name))
            files.append(.init(name: name))
        } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                  let url = try await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL,
                  url.scheme == "https" || url.scheme == "http" {
            if SharedTypes.accepts(url) {
                let name = try await download(url, into: folder)
                files.append(.init(name: name, url: url))
            } else if pageURL == nil {
                pageURL = url
            }
        }
    }

    private func copyFile(_ provider: NSItemProvider, type: UTType, into folder: URL) async throws -> String {
        let suggested = provider.suggestedName.map { ($0 as NSString).deletingPathExtension }
        return try await withCheckedThrowingContinuation { continuation in
            _ = provider.loadFileRepresentation(for: type, openInPlace: false) { url, _, error in
                guard let url else { return continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown)) }
                // The provider's copy disappears when this returns.
                let base = suggested ?? url.deletingPathExtension().lastPathComponent
                let ext = type.preferredFilenameExtension ?? url.pathExtension
                let name = Self.freeName("\(base).\(ext)", in: folder)
                do {
                    try FileManager.default.copyItem(at: url, to: folder.appendingPathComponent(name))
                    continuation.resume(returning: name)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Straight from the link to disk, so a big file never sits in memory.
    private func download(_ url: URL, into folder: URL) async throws -> String {
        let (temporary, response) = try await URLSession.shared.download(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        let name = free(response.suggestedFilename.flatMap { SharedTypes.accepts(URL(fileURLWithPath: $0)) ? $0 : nil } ?? url.lastPathComponent, in: folder)
        try FileManager.default.moveItem(at: temporary, to: folder.appendingPathComponent(name))
        return name
    }

    private func free(_ name: String, in folder: URL) -> String { Self.freeName(name, in: folder) }

    nonisolated static func freeName(_ name: String, in folder: URL) -> String {
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        var candidate = name
        var n = 2
        while FileManager.default.fileExists(atPath: folder.appendingPathComponent(candidate).path) {
            candidate = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
            n += 1
        }
        return candidate
    }

    func save() {
        guard let inbox, let folder, canSave else { return }
        phase = .saving
        let target: ShareRequest.Target = switch destination {
        case .newProject: .newProject(name: projectName.trimmingCharacters(in: .whitespacesAndNewlines))
        case .existing(let choice): .existing(relativePath: choice.relativePath, name: choice.name)
        }
        do {
            try inbox.submit(ShareRequest(files: files, pageURL: pageURL, title: title, target: target), in: folder)
            phase = .saved
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func cancel() {
        if let folder, phase != .saved { inbox?.discard(folder) }
        finish(true)
    }

    func done() { finish(false) }

    #if DEBUG
    /// A model already in `phase`, for previews: it collects and writes nothing.
    init(previewPhase phase: Phase, files: [ShareRequest.SharedFile] = [], pageURL: URL? = nil, projectName: String = "",
         choices: [ProjectChoice] = []) {
        items = []
        finish = { _ in }
        self.choices = choices
        self.phase = phase
        self.files = files
        self.pageURL = pageURL
        self.projectName = projectName
    }
    #endif
}
