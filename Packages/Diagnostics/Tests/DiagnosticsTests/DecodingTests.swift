// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import Diagnostics

func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
}

@Suite("Decoding MetricKit payloads")
struct DecodingTests {
    @Test("Xcode's simulated payload for current iOS: every kind, with the newer metadata")
    func simulatedCurrent() throws {
        let payload = try #require(DiagnosticPayload(jsonData: try fixture("simulated-current.json")))
        #expect(payload.skipped == 0)
        #expect(payload.isSimulated)
        #expect(Set(payload.diagnostics.map(\.kind)) == Set(DiagnosticKind.allCases))
        #expect(payload.timeStampEnd == Date(timeIntervalSince1970: 1_796_982_067))

        let crash = try #require(payload.diagnostics.first { $0.kind == .crash })
        #expect(crash.signal == 11)
        #expect(crash.exceptionType == 1)
        #expect(crash.metadata.bundleIdentifier == "app.thingforge")
        #expect(crash.metadata.isTestFlightApp == false)
        #expect(crash.metadata.pid == 4242)
        #expect(crash.exceptionReason?.name == "NSRangeException")
        #expect(crash.exceptionReason?.composedMessage?.contains("beyond bounds") == true)
        #expect(crash.metadata.writesLoadAddressAsOffset == false)
        let frame = try #require(crash.topFrames.first)
        #expect(frame.address == 74565)
        #expect(crash.offset(of: frame) == 123)

        #expect(payload.diagnostics.first { $0.kind == .hang }?.duration == 4.2)
        #expect(payload.diagnostics.first { $0.kind == .appLaunch }?.duration == 2.15)
        let cpu = try #require(payload.diagnostics.first { $0.kind == .cpuException })
        #expect(cpu.cpuTime == 60)
        #expect(cpu.sampledTime == 180)
        #expect(payload.diagnostics.first { $0.kind == .diskWriteException }?.bytesWritten == 1_073_741_824)
    }

    @Test("A damaged payload: bad entries are skipped, the rest still read, unknown fields kept")
    func damaged() throws {
        let payload = try #require(DiagnosticPayload(jsonData: try fixture("damaged.json")))
        #expect(payload.skipped == 2)
        #expect(payload.diagnostics.map(\.kind) == [.crash, .hang])
        #expect(payload.timeStampEnd == nil)
        #expect(payload.timeStampBegin != nil)
        #expect(payload.raw["someFutureKey"]?["nested"]?.array?.count == 3)

        let crash = payload.diagnostics[0]
        #expect(crash.raw["futureField"] == .bool(true))
        #expect(crash.version == "2")
        #expect(crash.signal == 6)
        #expect(crash.exceptionType == nil)
        #expect(crash.metadata.appVersion == "0.1")
        #expect(crash.callStackTree.callStackPerThread == true)
        let stack = try #require(crash.callStackTree.attributedStack)
        #expect(stack.threadAttributed == true)
        let root = try #require(stack.rootFrames.first)
        #expect(root.binaryUUID == nil)
        #expect(root.offsetIntoBinaryTextSegment == 0x1f40)
        #expect(root.address == 18_446_744_073_709_551_000)
        #expect(root.subFrames.count == 2)
        #expect(root.subFrames[0].address == nil)
        #expect(root.subFrames[0].binaryName == "Forge")
        #expect(root.subFrames[1].sampleCount == nil)
        #expect(crash.offset(of: root.subFrames[0]) == 4096)

        let hang = payload.diagnostics[1]
        #expect(hang.duration == nil)
        #expect(hang.callStackTree.callStacks.isEmpty)
        #expect(hang.topFrames.isEmpty)
    }

    @Test("Not JSON, or not an object, gives nil; an empty object gives an empty payload")
    func notAPayload() {
        #expect(DiagnosticPayload(jsonData: Data("nope".utf8)) == nil)
        #expect(DiagnosticPayload(jsonData: Data("[1,2]".utf8)) == nil)
        let empty = DiagnosticPayload(jsonData: Data("{}".utf8))
        #expect(empty?.diagnostics.isEmpty == true)
        #expect(empty?.isSimulated == false)
    }

    @Test("Meter's real iOS 14 crashes: deep stacks, load addresses where offsets belong")
    func meterRealReport() throws {
        let payload = try #require(DiagnosticPayload(jsonData: try fixture("third_party/meter/real_report.json")))
        #expect(payload.diagnostics.count == 2)
        #expect(!payload.isSimulated)
        let trap = payload.diagnostics[0]
        #expect(trap.metadata.writesLoadAddressAsOffset)
        #expect(CrashNames.cause(trap) == .swiftTrap)
        #expect(CrashNames.exception(trap.exceptionType) == "EXC_BREAKPOINT")
        #expect(CrashNames.signal(trap.signal) == "SIGTRAP")
        let path = trap.topFrames
        #expect(path.count > 10)
        for frame in path {
            let offset = try #require(trap.offset(of: frame))
            // A real offset into one binary's text, not a load address.
            #expect(offset < 0x1000_0000)
        }
        #expect(CrashNames.cause(payload.diagnostics[1]) == .badMemoryAccess)
    }

    @Test("Meter's uncaught-exception crash and Xcode's simulated payloads for iOS 14 and macOS 13")
    func meterOthers() throws {
        let exception = try #require(DiagnosticPayload(jsonData: try fixture("third_party/meter/ios_uncaugh_exception_payload.json")))
        #expect(exception.diagnostics.count == 1)
        #expect(exception.diagnostics[0].topFrames.count > 5)

        let ios14 = try #require(DiagnosticPayload(jsonData: try fixture("third_party/meter/xcode_simulated.json")))
        #expect(ios14.isSimulated)
        #expect(ios14.diagnostics.count == 4)
        #expect(ios14.diagnostics.first { $0.kind == .hang }?.duration == 20)
        #expect(ios14.diagnostics.first { $0.kind == .diskWriteException }?.bytesWritten == 2000)

        let mac = try #require(DiagnosticPayload(jsonData: try fixture("third_party/meter/xcode_simulated_macOS_13.json")))
        #expect(mac.diagnostics.count == 5)
        #expect(mac.diagnostics.first { $0.kind == .appLaunch }?.duration == 20)
        #expect(mac.diagnostics.first { $0.kind == .hang }?.metadata.bundleIdentifier == "com.chimehq.Edit")
        // Empty strings stay strings: the app fills version and build from its context.
        #expect(mac.diagnostics[0].metadata.appVersion == "")
    }

    @Test("A diagnostic's raw JSON round-trips through a stored report")
    func rawRoundTrip() throws {
        let payload = try #require(DiagnosticPayload(jsonData: try fixture("simulated-current.json")))
        let report = ProblemReport(diagnostic: payload.diagnostics[0], payloadBegin: payload.timeStampBegin,
                                   payloadEnd: payload.timeStampEnd, context: nil,
                                   receivedAt: Date(timeIntervalSince1970: 1_796_990_000))
        let back = try ProblemReport.decode(try report.exportData())
        #expect(back == report)
        #expect(back.diagnostic.raw["diagnosticMetaData"]?["exceptionReason"]?["arguments"]?.array?.count == 2)
    }
}

@Suite("MetricKit's formatted values")
struct FormatTests {
    @Test("Durations", arguments: [
        ("20 secs.", 20.0), ("4.20 sec", 4.2), ("1 min", 60), ("2,150 ms", 2.15), ("20000 ms", 20),
        ("1,5 s", 1.5), ("1 hr", 3600), ("350 ms", 0.35), ("7", 7),
    ])
    func durations(_ text: String, _ seconds: Double) {
        let value = MetricKitFormats.seconds(text)
        #expect(value != nil && abs(value! - seconds) < 1e-9, "\(text)")
    }

    @Test("Sizes", arguments: [
        ("2,000 byte", 2000.0), ("2000 byte", 2000), ("200,000 kB", 200_000_000), ("1.5 GB", 1.5e9), ("4 KiB", 4096),
    ])
    func sizes(_ text: String, _ bytes: Double) {
        #expect(MetricKitFormats.bytes(text) == bytes, "\(text)")
    }

    @Test("Unreadable values are nil, not zero")
    func unreadable() {
        #expect(MetricKitFormats.seconds("about a while") == nil)
        #expect(MetricKitFormats.seconds("") == nil)
        #expect(MetricKitFormats.seconds(nil) == nil)
        #expect(MetricKitFormats.seconds("20 furlongs") == nil)
        #expect(MetricKitFormats.bytes("12 parsecs") == nil)
    }

    @Test("Dates with and without a zone")
    func dates() {
        #expect(MetricKitFormats.date("2020-10-10 19:35:24 +0000") == Date(timeIntervalSince1970: 1_602_358_524))
        #expect(MetricKitFormats.date("2020-10-10 19:35:24") != nil)
        #expect(MetricKitFormats.date("2020-10-10T19:35:24Z") == Date(timeIntervalSince1970: 1_602_358_524))
        #expect(MetricKitFormats.date("yesterday") == nil)
    }
}
