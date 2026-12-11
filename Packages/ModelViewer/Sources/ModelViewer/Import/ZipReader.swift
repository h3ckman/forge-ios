// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Compression

/// Just enough of the ZIP format to read a 3MF package: the central directory, stored and
/// deflated entries. No ZIP64, encryption, or multi-disk archives (3MF files don't use them
/// in practice; the error says so if one does).
struct ZipReader {
    struct Entry {
        let name: String
        let method: UInt16
        let compressedSize: Int
        let size: Int
        let localHeaderOffset: Int
    }

    let data: Data
    let entries: [String: Entry]

    init(_ data: Data) throws {
        self.data = data
        guard let end = Self.findEndOfCentralDirectory(data) else {
            throw MeshImportError.malformed("not a 3MF (ZIP) package")
        }
        let count = Int(data.u16(end + 10))
        var offset = Int(data.u32(end + 16))
        guard offset != 0xFFFF_FFFF else { throw MeshImportError.malformed("ZIP64 packages aren't supported") }
        var entries: [String: Entry] = [:]
        for _ in 0..<count {
            guard offset + 46 <= data.count, data.u32(offset) == 0x0201_4B50 else {
                throw MeshImportError.malformed("the package's file list is damaged")
            }
            let method = data.u16(offset + 10)
            let compressed = Int(data.u32(offset + 20))
            let size = Int(data.u32(offset + 24))
            let nameLength = Int(data.u16(offset + 28))
            let extraLength = Int(data.u16(offset + 30))
            let commentLength = Int(data.u16(offset + 32))
            let local = Int(data.u32(offset + 42))
            guard offset + 46 + nameLength <= data.count else { throw MeshImportError.malformed("a file name is cut off") }
            let nameData = data.subdata(in: (data.startIndex + offset + 46)..<(data.startIndex + offset + 46 + nameLength))
            let name = String(decoding: nameData, as: UTF8.self)
            entries[name] = Entry(name: name, method: method, compressedSize: compressed, size: size, localHeaderOffset: local)
            offset += 46 + nameLength + extraLength + commentLength
        }
        self.entries = entries
    }

    /// The entry named `path`, with or without a leading slash, matched case-insensitively
    /// (3MF part names are case-insensitive).
    func entry(_ path: String) -> Entry? {
        let trimmed = path.hasPrefix("/") ? String(path.dropFirst()) : path
        if let e = entries[trimmed] { return e }
        return entries.first { $0.key.caseInsensitiveCompare(trimmed) == .orderedSame }?.value
    }

    func contents(of entry: Entry) throws -> Data {
        let h = entry.localHeaderOffset
        guard h + 30 <= data.count, data.u32(h) == 0x0403_4B50 else {
            throw MeshImportError.malformed("\(entry.name) can't be found in the package")
        }
        let start = h + 30 + Int(data.u16(h + 26)) + Int(data.u16(h + 28))
        guard start + entry.compressedSize <= data.count else { throw MeshImportError.malformed("\(entry.name) is cut off") }
        let raw = data.subdata(in: (data.startIndex + start)..<(data.startIndex + start + entry.compressedSize))
        switch entry.method {
        case 0: return raw
        case 8: return try Self.inflate(raw, size: entry.size)
        default: throw MeshImportError.malformed("\(entry.name) uses an unsupported compression")
        }
    }

    /// Raw DEFLATE (what ZIP stores) through Apple's Compression; its ZLIB algorithm is raw DEFLATE.
    static func inflate(_ input: Data, size: Int) throws -> Data {
        guard size > 0 else { return Data() }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { out in
            input.withUnsafeBytes { inp in
                compression_decode_buffer(
                    out.bindMemory(to: UInt8.self).baseAddress!, size,
                    inp.bindMemory(to: UInt8.self).baseAddress!, input.count,
                    nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw MeshImportError.malformed("a part of the package can't be decompressed") }
        return output
    }

    static func findEndOfCentralDirectory(_ data: Data) -> Int? {
        guard data.count >= 22 else { return nil }
        let lowest = max(0, data.count - 22 - 0xFFFF)
        var i = data.count - 22
        while i >= lowest {
            if data.u32(i) == 0x0605_4B50 { return i }
            i -= 1
        }
        return nil
    }
}

extension Data {
    func u16(_ offset: Int) -> UInt16 {
        withUnsafeBytes { UInt16(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt16.self)) }
    }

    func u32(_ offset: Int) -> UInt32 {
        withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self)) }
    }
}
