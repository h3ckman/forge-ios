// SPDX-License-Identifier: MPL-2.0
import Foundation
#if canImport(MachO)
import MachO
#endif

/// The UUIDs of the app's own loaded binaries (the executable and the frameworks inside its
/// bundle), read from their Mach-O `LC_UUID` load commands. Reports name binaries by UUID,
/// and these say which frames are ours and which dSYMs to symbolicate them with.
public enum BinaryImages {
    public struct Snapshot: Sendable, Hashable {
        public var main: UUID?
        public var own: [BinaryImage]
    }

    /// Reads the images loaded now whose path is inside `bundlePath`. Empty where there is
    /// no dyld.
    public static func own(bundlePath: String = Bundle.main.bundlePath) -> Snapshot {
        #if canImport(MachO)
        var main: UUID?
        var own: [BinaryImage] = []
        let mainPath = Bundle.main.executableURL?.resolvingSymlinksInPath().path
        for i in 0..<_dyld_image_count() {
            guard let cName = _dyld_get_image_name(i), let header = _dyld_get_image_header(i) else { continue }
            let path = String(cString: cName)
            guard path.hasPrefix(bundlePath) || path == mainPath, let uuid = uuid(of: header) else { continue }
            let name = (path as NSString).lastPathComponent
            if path == mainPath || (main == nil && i == 0) { main = uuid }
            if let image = BinaryImage(name: name, uuid: uuid) { own.append(image) }
        }
        return Snapshot(main: main, own: own)
        #else
        return Snapshot(main: nil, own: [])
        #endif
    }

    #if canImport(MachO)
    /// The `LC_UUID` of a loaded 64-bit Mach-O image.
    static func uuid(of header: UnsafePointer<mach_header>) -> UUID? {
        guard header.pointee.magic == MH_MAGIC_64 else { return nil }
        var command = UnsafeRawPointer(header).advanced(by: MemoryLayout<mach_header_64>.size)
        for _ in 0..<header.pointee.ncmds {
            let load = command.load(as: load_command.self)
            if load.cmd == UInt32(LC_UUID) {
                let u = command.load(as: uuid_command.self).uuid
                return UUID(uuid: u)
            }
            guard load.cmdsize > 0 else { return nil }
            command = command.advanced(by: Int(load.cmdsize))
        }
        return nil
    }
    #endif
}
