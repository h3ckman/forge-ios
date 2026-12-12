// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Tier 0 (forge D-39): no printer on the network, just a folder to put G-code in.
/// The folder is whatever the person picked: a folder in Files, an SD card in a
/// USB-C reader (through the document picker), or a temporary folder the app then
/// hands to the share sheet or AirDrop. The printer reads the file from there.
///
/// It adopts `FileUploading` only: no state, no job control, no E-stop. Writes
/// never overwrite (a second `cube.gcode` becomes `cube 2.gcode`) and are read
/// back to verify them, since SD cards fail quietly. It removes only files it
/// wrote itself (D-12). Access to a security-scoped folder is the caller's to
/// start and stop around these calls.
public actor ExportConnection: PrinterConnection, FileUploading {
    /// File extensions the listing shows.
    public static let printableExtensions: Set<String> = ["gcode", "gco", "g", "bgcode"]

    public nonisolated let folder: URL
    public private(set) var connectionState: ConnectionState = .disconnected
    public let identity: PrinterIdentity
    public let capabilities: Set<PrinterCapability> = [.fileUploading]
    public let currentSnapshot = PrinterSnapshot()

    /// Paths (relative to `folder`) written by this connection.
    private var written: Set<String> = []
    private let eventBroadcast = Broadcast<PrinterEvent>(bufferSize: 64)

    /// Whether writes go through `NSFileCoordinator` (where it exists). Leave it on;
    /// tests in a sandbox without the coordination service turn it off.
    public nonisolated let coordinatesWrites: Bool

    public init(folder: URL, coordinatesWrites: Bool = true) {
        self.folder = folder
        self.coordinatesWrites = coordinatesWrites
        identity = PrinterIdentity(connector: .export, hostname: folder.lastPathComponent)
    }

    // MARK: - PrinterConnection

    /// Checks that the folder exists. Nothing stays open.
    public func connect() async throws {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            setConnectionState(.disconnected)
            throw PrinterError.transport("The folder \(folder.lastPathComponent) isn't available.")
        }
        setConnectionState(.connected)
    }

    public func disconnect() async {
        setConnectionState(.disconnected)
    }

    public func snapshots() async -> AsyncStream<PrinterSnapshot> {
        // The snapshot never changes: one element, then the stream stays open
        // until the caller drops it, like every other connector's.
        let (stream, continuation) = AsyncStream.makeStream(of: PrinterSnapshot.self)
        continuation.yield(currentSnapshot)
        return stream
    }

    public func events() async -> AsyncStream<PrinterEvent> {
        eventBroadcast.subscribe()
    }

    private func setConnectionState(_ state: ConnectionState) {
        guard state != connectionState else { return }
        connectionState = state
        eventBroadcast.yield(.connection(state))
    }

    // MARK: - FileUploading

    public func files() async throws -> [RemoteFile] {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { throw PrinterError.transport("Can't read \(folder.lastPathComponent).") }

        var result: [RemoteFile] = []
        let base = folder.standardizedFileURL.pathComponents
        let urls = enumerator.allObjects.compactMap { $0 as? URL }
        for url in urls {
            guard Self.printableExtensions.contains(url.pathExtension.lowercased()) else { continue }
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile ?? true else { continue }
            let components = url.standardizedFileURL.pathComponents
            let relative = components.count > base.count ? components.dropFirst(base.count).joined(separator: "/") : url.lastPathComponent
            result.append(RemoteFile(path: relative, modified: values?.contentModificationDate, size: values?.fileSize))
        }
        return result.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    /// Writes the file into the folder (or `options.folder` under it). Starting a
    /// print isn't possible from here: the person starts it on the printer.
    public func upload(_ data: Data, filename: String, options: UploadOptions) async throws -> UploadResult {
        guard !options.startPrint else {
            throw PrinterError.unsupported("An exported file is started on the printer itself.")
        }
        let name = try Self.safeComponent(filename)
        var directory = folder
        var relativeDirectory: [String] = []
        if let sub = options.folder {
            for part in sub.split(separator: "/") {
                let component = try Self.safeComponent(String(part))
                directory.appendPathComponent(component, isDirectory: true)
                relativeDirectory.append(component)
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        let target = Self.unusedURL(for: name, in: directory)
        try Self.write(data, to: target, coordinated: coordinatesWrites)
        if options.verifyChecksum {
            let readBack = try Data(contentsOf: target)
            guard readBack == data else {
                throw PrinterError.checksumMismatch("\(target.lastPathComponent) reads back differently. Try another card or reader.")
            }
        }

        let relative = (relativeDirectory + [target.lastPathComponent]).joined(separator: "/")
        written.insert(relative)
        let file = RemoteFile(path: relative, modified: Date(), size: data.count)
        eventBroadcast.yield(.filesChanged(action: "create_file", file: file))
        return UploadResult(file: file, checksum: options.verifyChecksum ? Checksum.sha256Hex(data) : nil)
    }

    /// Removes a file this connection wrote. Everything else in the folder is the
    /// person's, and Forge doesn't delete their files (D-12).
    public func deleteFile(_ path: String) async throws {
        guard written.contains(path) else {
            throw PrinterError.notAllowed("Thingforge only removes files it exported in this session.")
        }
        try FileManager.default.removeItem(at: folder.appendingPathComponent(path))
        written.remove(path)
        eventBroadcast.yield(.filesChanged(action: "delete_file", file: RemoteFile(path: path)))
    }

    // MARK: - Helpers

    /// One path component, without separators or a leading dot.
    static func safeComponent(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != ".", trimmed != "..", !trimmed.contains("/"), !trimmed.contains("\\"),
              !trimmed.hasPrefix(".")
        else { throw PrinterError.unsupported("Not a file name: \(name)") }
        return trimmed
    }

    /// `name`, or `name 2`, `name 3`… if it's taken.
    static func unusedURL(for name: String, in directory: URL) -> URL {
        let candidate = directory.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: candidate.path) else { return candidate }
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var n = 2
        while true {
            let numbered = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
            let url = directory.appendingPathComponent(numbered)
            if !FileManager.default.fileExists(atPath: url.path) { return url }
            n += 1
        }
    }

    /// Writes without replacing anything, coordinated where file coordination exists
    /// (Files providers and iCloud need it).
    static func write(_ data: Data, to url: URL, coordinated: Bool) throws {
        #if canImport(Darwin)
        guard coordinated else {
            do { try data.write(to: url, options: [.withoutOverwriting]) } catch { throw PrinterError.transport(error.localizedDescription) }
            return
        }
        var coordinationError: NSError?
        var writeError: (any Error)?
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: [], error: &coordinationError) { coordinated in
            do { try data.write(to: coordinated, options: [.withoutOverwriting]) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw PrinterError.transport(error.localizedDescription) }
        #else
        do { try data.write(to: url, options: [.withoutOverwriting]) } catch { throw PrinterError.transport(error.localizedDescription) }
        #endif
    }
}
