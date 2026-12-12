// SPDX-License-Identifier: MPL-2.0
#if canImport(CryptoKit)
import CatalogKit
import CryptoKit
import Foundation

extension CatalogChecksum {
    /// Whether the file at `url` has this hash. Reads it in pieces, so big models don't sit
    /// in memory twice.
    public func matches(fileAt url: URL) throws -> Bool {
        try Self.of(fileAt: url, algorithm: algorithm) == self
    }

    /// The checksum of the file at `url` with `algorithm`.
    public static func of(fileAt url: URL, algorithm: Algorithm) throws -> CatalogChecksum {
        let digest: String
        switch algorithm {
        case .md5: digest = try hash(url, Insecure.MD5())
        case .sha1: digest = try hash(url, Insecure.SHA1())
        case .sha256: digest = try hash(url, SHA256())
        case .sha512: digest = try hash(url, SHA512())
        }
        return CatalogChecksum(algorithm: algorithm, hex: digest)!
    }

    private static func hash<H: HashFunction>(_ url: URL, _ function: H) throws -> String {
        var function = function
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            function.update(data: chunk)
        }
        return function.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
#endif
