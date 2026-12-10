// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

enum Checksum {
    /// Lowercase hex SHA-256, or `nil` where no hash implementation is available.
    static func sha256Hex(_ data: Data) -> String? {
        #if canImport(CryptoKit)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        #else
        // TODO: SHA-256 on Linux without third-party dependencies (a small
        // in-package implementation, or swift-crypto if D-23 allows it). Until
        // then uploads from Linux go without a checksum.
        return nil
        #endif
    }
}

/// Builds a `multipart/form-data` body.
struct MultipartForm {
    let boundary: String
    private var body = Data()

    init(boundary: String = "PrinterKit-\(UUID().uuidString)") {
        self.boundary = boundary
    }

    var contentType: String { "multipart/form-data; boundary=\(boundary)" }

    mutating func addField(_ name: String, _ value: String) {
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"\(Self.escape(name))\"\r\n\r\n")
        append(value)
        append("\r\n")
    }

    mutating func addFile(_ name: String, filename: String, contentType: String, data: Data) {
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"\(Self.escape(name))\"; filename=\"\(Self.escape(filename))\"\r\n")
        append("Content-Type: \(contentType)\r\n\r\n")
        body.append(data)
        append("\r\n")
    }

    func finished() -> Data {
        var result = body
        result.append(Data("--\(boundary)--\r\n".utf8))
        return result
    }

    private mutating func append(_ string: String) {
        body.append(Data(string.utf8))
    }

    private static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "")
    }
}

/// Runs `operation`, failing with `.timeout(method:)` after `timeout`.
func withTimeout<T: Sendable>(
    _ timeout: Duration, method: String, _ operation: @escaping @Sendable () async throws -> T
) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(for: timeout)
            throw PrinterError.timeout(method: method)
        }
        defer { group.cancelAll() }
        guard let result = try await group.next() else { throw PrinterError.cancelled }
        return result
    }
}

/// Percent-encodes each segment of a file path for use in a URL path.
func encodePathSegments(_ path: String) -> String {
    var allowed = CharacterSet.urlPathAllowed
    allowed.remove(charactersIn: "/?#")
    return path.split(separator: "/", omittingEmptySubsequences: true)
        .map { $0.addingPercentEncoding(withAllowedCharacters: allowed) ?? String($0) }
        .joined(separator: "/")
}
