// SPDX-License-Identifier: MPL-2.0
import CryptoKit
import Foundation
import Observation

/// Where Forge's model file comes from, how far a download is, and whether the file on disk
/// is the one we shipped. The file is never in the app binary (forge D-51): it's an Apple-
/// hosted Background Assets pack where the build is set up for one (`BAHasManagedAssetPacks`
/// in Info.plist), otherwise our own GitHub release (D-24: no third-party host), resumable
/// and checked against its SHA-256 before first use.
@MainActor @Observable
public final class LocalModelStore {
    public enum State: Sendable, Equatable {
        case notDownloaded
        /// Held back on purpose; the reason says what to change, or the person can start it anyway.
        case waiting(String)
        case downloading(fraction: Double)
        case verifying
        case ready
        case failed(String)
    }

    public let model: LocalModel
    public private(set) var state: State = .notDownloaded
    /// Whether the download may use cellular data (off by default: it's over a gigabyte).
    public var allowsCellular: Bool {
        didSet { defaults.set(allowsCellular, forKey: Self.cellularKey) }
    }

    @ObservationIgnored public nonisolated let directory: URL
    @ObservationIgnored private let source: any LocalModelSource
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let isLowPower: @Sendable () -> Bool
    @ObservationIgnored private var task: Task<Void, Never>?
    private static let cellularKey = "ai.localModel.allowsCellular"

    public init(model: LocalModel = .forDevice(), directory: URL = LocalModelStore.defaultDirectory, source: (any LocalModelSource)? = nil,
                defaults: UserDefaults = .standard,
                isLowPower: @escaping @Sendable () -> Bool = { ProcessInfo.processInfo.isLowPowerModeEnabled }) {
        self.model = model
        self.directory = directory
        self.defaults = defaults
        self.isLowPower = isLowPower
        self.source = source ?? Self.defaultSource(for: model, directory: directory)
        allowsCellular = defaults.bool(forKey: Self.cellularKey)
    }

    /// Application Support/Models, kept out of backups: the file can always be downloaded again.
    public nonisolated static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Models", isDirectory: true)
    }

    nonisolated static func defaultSource(for model: LocalModel, directory: URL) -> any LocalModelSource {
        #if canImport(BackgroundAssets) && !os(macOS)
        if #available(iOS 27, visionOS 27, *), Bundle.main.object(forInfoDictionaryKey: "BAHasManagedAssetPacks") as? Bool == true {
            return AppleHostedPackSource()
        }
        #endif
        return GitHubReleaseSource(directory: directory)
    }

    /// The model file, if it's here and checked. Safe from any thread: what the provider asks.
    public nonisolated func locate() async -> URL? {
        await source.verifiedFile(for: model)
    }

    /// Reads the state from disk.
    public func refresh() async {
        guard task == nil else { return }
        state = await locate() == nil ? .notDownloaded : .ready
    }

    /// Starts or resumes the download. Waits instead in Low Power Mode unless `anyway`.
    public func download(anyway: Bool = false) {
        guard task == nil, state != .ready else { return }
        if !anyway, isLowPower() {
            state = .waiting(String(localized: "Waiting until Low Power Mode is off."))
            return
        }
        state = .downloading(fraction: 0)
        let source = self.source, model = self.model
        let network = LocalModelSourceNetwork(allowsCellular: allowsCellular)
        task = Task { [weak self] in
            do {
                try await source.fetch(model, network: network) { fraction in
                    Task { @MainActor in
                        guard let self, case .downloading = self.state else { return }
                        self.state = fraction >= 1 ? .verifying : .downloading(fraction: fraction)
                    }
                }
                await MainActor.run { self?.state = .verifying }
                let ok = await source.verify(model)
                await MainActor.run { self?.state = ok ? .ready : .failed(LocalModelError.checksumMismatch.description) }
            } catch is CancellationError {
                await MainActor.run { self?.state = .notDownloaded }
            } catch {
                let message = (error as? LocalModelError)?.description ?? error.localizedDescription
                await MainActor.run { self?.state = .failed(message) }
            }
            await MainActor.run { self?.task = nil }
        }
    }

    /// Stops the download; a GitHub download keeps what it has and resumes next time.
    public func cancel() {
        task?.cancel()
        task = nil
        state = .notDownloaded
    }

    /// Removes the model from this device. The provider must be unloaded first.
    public func delete() async throws {
        cancel()
        try await source.remove(model)
        state = .notDownloaded
    }
}

/// What the person allowed the download to use.
public struct LocalModelSourceNetwork: Sendable, Hashable {
    public var allowsCellular: Bool
    public init(allowsCellular: Bool) { self.allowsCellular = allowsCellular }
}

/// Where the model file comes from.
public protocol LocalModelSource: Sendable {
    /// Downloads the file (resuming where it can), reporting progress from 0 to 1.
    func fetch(_ model: LocalModel, network: LocalModelSourceNetwork, progress: @escaping @Sendable (Double) -> Void) async throws
    /// Checks the downloaded file against `model.sha256`; true if it matches.
    func verify(_ model: LocalModel) async -> Bool
    /// The file, if downloaded and verified.
    func verifiedFile(for model: LocalModel) async -> URL?
    func remove(_ model: LocalModel) async throws
}

extension LocalModelSource {
    /// SHA-256 of a file in 4 MB pieces, off the caller's thread.
    static func sha256(of file: URL) async -> String? {
        await Task.detached(priority: .utility) {
            guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
            defer { try? handle.close() }
            var hasher = SHA256()
            while true {
                if Task.isCancelled { return nil }
                guard let chunk = try? handle.read(upToCount: 4 << 20), !chunk.isEmpty else { break }
                hasher.update(data: chunk)
            }
            return hasher.finalize().map { String(format: "%02x", $0) }.joined()
        }.value
    }
}

/// Our own GitHub release: the file at `model.download`, saved in `directory`, with a
/// `.verified` marker holding the checksum once it matches. A stopped download leaves its
/// resume data next to the file and picks up from there.
public struct GitHubReleaseSource: LocalModelSource {
    public let directory: URL
    private let session: @Sendable (URLSessionConfiguration) -> URLSession

    public init(directory: URL, session: @escaping @Sendable (URLSessionConfiguration) -> URLSession = { URLSession(configuration: $0) }) {
        self.directory = directory
        self.session = session
    }

    func file(_ model: LocalModel) -> URL { directory.appendingPathComponent(model.fileName) }
    func marker(_ model: LocalModel) -> URL { directory.appendingPathComponent(model.fileName + ".verified") }
    func resumeData(_ model: LocalModel) -> URL { directory.appendingPathComponent(model.fileName + ".resume") }

    public func verifiedFile(for model: LocalModel) async -> URL? {
        guard FileManager.default.fileExists(atPath: file(model).path),
              let mark = try? String(contentsOf: marker(model), encoding: .utf8), mark == model.sha256 else { return nil }
        return file(model)
    }

    public func fetch(_ model: LocalModel, network: LocalModelSourceNetwork, progress: @escaping @Sendable (Double) -> Void) async throws {
        try prepareDirectory()
        if await verifiedFile(for: model) != nil { progress(1); return }
        let configuration = URLSessionConfiguration.default
        configuration.allowsCellularAccess = network.allowsCellular
        configuration.allowsExpensiveNetworkAccess = network.allowsCellular
        configuration.allowsConstrainedNetworkAccess = false  // Low Data Mode
        configuration.waitsForConnectivity = true
        configuration.timeoutIntervalForResource = 60 * 60 * 6
        let urlSession = session(configuration)
        defer { urlSession.finishTasksAndInvalidate() }

        let delegate = DownloadProgress(expected: model.byteCount, report: progress)
        let resumeURL = resumeData(model)
        let saved = try? Data(contentsOf: resumeURL)
        let downloaded: URL
        do {
            if let saved {
                (downloaded, _) = try await urlSession.download(resumeFrom: saved, delegate: delegate)
            } else {
                (downloaded, _) = try await urlSession.download(from: model.download, delegate: delegate)
            }
        } catch let error as URLError {
            if let data = error.downloadTaskResumeData { try? data.write(to: resumeURL) } else if saved != nil { try? FileManager.default.removeItem(at: resumeURL) }
            if error.code == .cancelled { throw CancellationError() }
            throw error
        }
        try? FileManager.default.removeItem(at: resumeURL)
        try? FileManager.default.removeItem(at: file(model))
        try FileManager.default.moveItem(at: downloaded, to: file(model))
        progress(1)
    }

    public func verify(_ model: LocalModel) async -> Bool {
        guard let digest = await Self.sha256(of: file(model)), digest == model.sha256 else {
            try? FileManager.default.removeItem(at: file(model))
            return false
        }
        try? Data(digest.utf8).write(to: marker(model))
        return true
    }

    public func remove(_ model: LocalModel) async throws {
        for url in [file(model), marker(model), resumeData(model)] where FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    private func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var url = directory
        try url.setResourceValues(values)
    }
}

/// Reports a download's progress.
private final class DownloadProgress: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let expected: Int64
    let report: @Sendable (Double) -> Void

    init(expected: Int64, report: @escaping @Sendable (Double) -> Void) {
        self.expected = expected
        self.report = report
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let total = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : expected
        if total > 0 { report(min(0.999, Double(totalBytesWritten) / Double(total))) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}
}

#if canImport(BackgroundAssets) && !os(macOS)
import BackgroundAssets
import System

/// An Apple-hosted Background Assets pack (`model.assetPackID`) holding the model file. The
/// system downloads it (in the background, on the network the person allows for App Store
/// downloads) and checks it; we still compare the SHA-256 once before first use.
@available(iOS 27, visionOS 27, *)
public struct AppleHostedPackSource: LocalModelSource {
    public init() {}

    public func fetch(_ model: LocalModel, network: LocalModelSourceNetwork, progress: @escaping @Sendable (Double) -> Void) async throws {
        let manager = AssetPackManager.shared
        let pack = try await manager.assetPack(withID: model.assetPackID)
        let watcher = Task {
            for await update in manager.statusUpdates(forAssetPackWithID: model.assetPackID) {
                if case .downloading(_, let p) = update { progress(p.fractionCompleted) }
            }
        }
        defer { watcher.cancel() }
        try await manager.ensureLocalAvailability(of: pack)
        progress(1)
    }

    private func url(_ model: LocalModel) -> URL? {
        guard AssetPackManager.shared.assetPackIsAvailableLocally(withID: model.assetPackID) else { return nil }
        return try? AssetPackManager.shared.url(for: FilePath(model.fileName))
    }

    private var verifiedKey: String { "ai.localModel.verifiedPack" }

    public func verify(_ model: LocalModel) async -> Bool {
        guard let file = url(model), let digest = await Self.sha256(of: file) else { return false }
        let ok = digest == model.sha256
        if ok { UserDefaults.standard.set(model.sha256, forKey: verifiedKey) }
        return ok
    }

    public func verifiedFile(for model: LocalModel) async -> URL? {
        guard UserDefaults.standard.string(forKey: verifiedKey) == model.sha256 else { return nil }
        return url(model)
    }

    public func remove(_ model: LocalModel) async throws {
        UserDefaults.standard.removeObject(forKey: verifiedKey)
        try await AssetPackManager.shared.remove(assetPackWithID: model.assetPackID)
    }
}
#endif
