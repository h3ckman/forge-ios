// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit

/// Reading a long `klippy.log` by byte range from the Moonraker connector: only the bytes
/// asked for cross the network, and a host that ignores ranges still gives the same text.
@Suite("Moonraker log ranges")
struct LogRangeTests {
    /// 100 MB of numbered lines, like a printer's log after a few weeks.
    static let bigLog: Data = {
        var data = Data()
        data.reserveCapacity(100_000_000)
        var n = 0
        while data.count < 100_000_000 {
            data.append(contentsOf: "Stats \(n).0: gcodein=0 mcu: mcu_awake=0.012 bytes_write=\(n * 40) extruder: target=0 temp=24.6 pwm=0.000\n".utf8)
            n += 1
        }
        return data
    }()

    @Test("The end of a 100 MB log costs only the bytes asked for")
    func tailOfBigLog() async throws {
        let http = RangeServingHTTPClient(file: Self.bigLog)
        let host = try makeHost(server: try MockMoonraker(), http: http)
        let tail = try await host.readLog("klippy.log", lastBytes: 8_000_000)
        #expect(await http.bytesSent == 8_000_000)
        #expect(await http.requests.last?.headers["Range"] == "bytes=-8000000")
        #expect(tail.isTail)
        #expect(tail.totalBytes == Self.bigLog.count)
        #expect(tail.offset == Self.bigLog.count - 8_000_000)
        #expect(tail.text.utf8.count == 8_000_000)
    }

    @Test("Bytes before the tail come by Range: bytes=a-b, exactly")
    func earlierBytes() async throws {
        let http = RangeServingHTTPClient(file: Self.bigLog)
        let host = try makeHost(server: try MockMoonraker(), http: http)
        let start = Self.bigLog.count - 8_000_000
        let earlier = try await host.readLog("klippy.log", bytes: (start - 1_000_000)..<start)
        #expect(await http.requests.last?.headers["Range"] == "bytes=\(start - 1_000_000)-\(start - 1)")
        #expect(await http.bytesSent == 1_000_000)
        #expect(earlier.offset == start - 1_000_000)
        #expect(earlier.totalBytes == Self.bigLog.count)
        #expect(Data(earlier.text.utf8) == Self.bigLog.subdata(in: (start - 1_000_000)..<start))
    }

    @Test("A range past the start is clamped; an empty one asks for nothing")
    func clamped() async throws {
        let http = RangeServingHTTPClient(file: Data("0123456789".utf8))
        let host = try makeHost(server: try MockMoonraker(), http: http)
        let first = try await host.readLog("klippy.log", bytes: -5..<4)
        #expect(first.text == "0123")
        #expect(first.offset == 0)
        let none = try await host.readLog("klippy.log", bytes: 4..<4)
        #expect(none.text.isEmpty)
        #expect(await http.requests.count == 1)
    }

    @Test("A host that ignores Range sends the whole file; the same bytes are kept")
    func rangeIgnored() async throws {
        let http = MockHTTPClient(response: HTTPResponse(status: 200, body: Data("0123456789".utf8)))
        let host = try makeHost(server: try MockMoonraker(), http: http)
        let middle = try await host.readLog("klippy.log", bytes: 3..<7)
        #expect(middle.text == "3456")
        #expect(middle.offset == 3)
        #expect(middle.totalBytes == 10)
        let tail = try await host.readLog("klippy.log", lastBytes: 4)
        #expect(tail.offset == 6)
    }

    @Test("The whole log's address, for a browser")
    func url() throws {
        let host = try makeHost(server: try MockMoonraker())
        #expect(host.logURL("klippy.log")?.absoluteString == "http://printer.local:7125/server/files/logs/klippy.log")
    }

    @Test("Content-Range's first byte")
    func contentRange() {
        #expect(MoonrakerConnection.firstByte(fromContentRange: "bytes 100-199/2000") == 100)
        #expect(MoonrakerConnection.firstByte(fromContentRange: nil) == nil)
    }
}
