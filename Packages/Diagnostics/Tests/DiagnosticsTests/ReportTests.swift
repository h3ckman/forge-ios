// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import Diagnostics

/// A hang or crash in Thingforge's own binary on the Prepare screen.
enum Samples {
    static let app = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    static let uikit = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!

    static func stack(_ frames: [(UUID, String, UInt64)]) -> CallStackTree {
        var frame: Frame?
        for (uuid, name, offset) in frames.reversed() {
            frame = Frame(binaryUUID: uuid, binaryName: name, address: 0x1_0000_0000 + offset,
                          offsetIntoBinaryTextSegment: offset, sampleCount: 1, subFrames: frame.map { [$0] } ?? [])
        }
        return CallStackTree(callStackPerThread: true, callStacks: [
            CallStack(threadAttributed: false, rootFrames: [Frame(binaryUUID: uikit, binaryName: "UIKitCore", address: 1, offsetIntoBinaryTextSegment: 1)]),
            CallStack(threadAttributed: true, rootFrames: frame.map { [$0] } ?? []),
        ])
    }

    static let ownFrames: [(UUID, String, UInt64)] = [
        (app, "Forge", 0x1a2b0), (app, "Forge", 0x1c000), (uikit, "UIKitCore", 0x5000), (app, "Forge", 0x400),
        (uikit, "UIKitCore", 0x6000), (uikit, "UIKitCore", 0x7000),
    ]

    static func hang(seconds: Double = 4.2, frames: [(UUID, String, UInt64)] = ownFrames) -> Diagnostic {
        Diagnostic(kind: .hang, metadata: DiagnosticMetadata(appVersion: "0.1.0", appBuild: "42", osVersion: "iPhone OS 27.0 (24A5300a)", deviceType: "iPhone18,2"),
                   callStackTree: stack(frames), duration: seconds)
    }

    static func crash(signal: Int = 5, exception: Int = 6) -> Diagnostic {
        Diagnostic(kind: .crash, metadata: DiagnosticMetadata(appVersion: "0.1.0", appBuild: "42"),
                   callStackTree: stack(ownFrames), exceptionType: exception, signal: signal,
                   terminationReason: "Namespace SIGNAL, Code 0x5")
    }

    static func context(screen: ContextTag? = ContextTag("prepare"), at date: Date = .now, build: String = "42") -> DiagnosticsContext {
        var c = DiagnosticsContext(capturedAt: date)
        c.setApp(version: "0.1.0", build: build)
        c.setBinaries(app: app, own: [BinaryImage(name: "Forge", uuid: app)!])
        c.setDevice(model: "iPhone18,2", os: "iOS 27.0")
        c.screen = screen
        c.connector = ContextTag("moonraker")
        return c
    }
}

@Suite("Signatures")
struct SignatureTests {
    @Test("Stable: the same frames give the same value, in any process, matching the Python script")
    func stable() {
        let a = ReportSignature(Samples.hang())
        let b = ReportSignature(Samples.hang(seconds: 9))
        #expect(a == b)
        #expect(a.value.count == 16)
        #expect(a.basis == "hang|11111111-2222-3333-4444-555555555555+0x1a2b0|11111111-2222-3333-4444-555555555555+0x1c000|aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee+0x5000|11111111-2222-3333-4444-555555555555+0x400|aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee+0x6000")
        // The vector tools/diagnostics/test_diagnostics.py checks too.
        #expect(ReportSignature.fnv1a64("hang|x+0x1") == "853f80ef9fb4c029")
        #expect(ReportSignature.fnv1a64("") == "cbf29ce484222325")
    }

    @Test("The same values tools/diagnostics/reports.py computes for the same payloads")
    func matchesPython() throws {
        let real = try #require(DiagnosticPayload(jsonData: try fixture("third_party/meter/real_report.json")))
        #expect(real.diagnostics.map { ReportSignature($0).value } == ["981e579095450b0a", "91a71ecd2b3d5a4d"])
        let simulated = try #require(DiagnosticPayload(jsonData: try fixture("simulated-current.json")))
        let byKind = Dictionary(uniqueKeysWithValues: simulated.diagnostics.map { ($0.kind, ReportSignature($0).value) })
        #expect(byKind[.crash] == "b14b8a1dc0819b55")
        #expect(byKind[.hang] == "49f982cffa073726")
        #expect(byKind[.appLaunch] == "6ed40069f4353ef0")
    }

    @Test("Different top frames, kinds or crash endings differ; frames below the fifth don't count")
    func distinguishes() {
        let base = ReportSignature(Samples.hang())
        var other = Samples.ownFrames
        other[0].2 = 0x1a2b4
        #expect(ReportSignature(Samples.hang(frames: other)) != base)
        var deep = Samples.ownFrames
        deep[5].2 = 0x9999
        #expect(ReportSignature(Samples.hang(frames: deep)) == base)
        #expect(ReportSignature(Samples.crash()) != ReportSignature(Samples.crash(signal: 11, exception: 1)))
        var crashAsHang = Samples.crash()
        crashAsHang.kind = .hang
        #expect(ReportSignature(crashAsHang).value == base.value)
    }

    @Test("Load addresses written as offsets (iOS 14/15) give the same signature as true offsets")
    func loadAddressQuirk() {
        var quirky = Samples.hang()
        quirky.metadata.osVersion = "iPhone OS 15.2 (19C56)"
        func rewrite(_ f: Frame) -> Frame {
            var f = f
            f.offsetIntoBinaryTextSegment = 0x1_0000_0000
            f.subFrames = f.subFrames.map(rewrite)
            return f
        }
        quirky.callStackTree.callStacks[1].rootFrames = quirky.callStackTree.callStacks[1].rootFrames.map(rewrite)
        #expect(ReportSignature(quirky) == ReportSignature(Samples.hang()))
    }

    @Test("The hottest path of a merged tree")
    func heaviestPath() {
        let tree = CallStack(rootFrames: [
            Frame(binaryName: "a", sampleCount: 2),
            Frame(binaryName: "b", sampleCount: 8, subFrames: [Frame(binaryName: "c", sampleCount: 1), Frame(binaryName: "d", sampleCount: 7)]),
        ])
        #expect(tree.heaviestPath.compactMap(\.binaryName) == ["b", "d"])
    }
}

@Suite("Summaries")
struct SummaryTests {
    @Test("A hang names its length and the screen")
    func hang() {
        let s = ReportSummary(Samples.hang(), context: Samples.context())
        #expect(s.english == "Thingforge stopped responding for 4.2 s on Prepare")
        #expect(s.duration == 4.2)
        #expect(s.screen == ContextTag("prepare"))
        #expect(s.inOwnCode == true)
    }

    @Test("A crash names how it ended")
    func crash() {
        let s = ReportSummary(Samples.crash(), context: Samples.context(screen: ContextTag("printer.doctor")))
        #expect(s.english == "Thingforge quit unexpectedly on Printer Doctor (EXC_BREAKPOINT / SIGTRAP)")
        #expect(s.cause == .swiftTrap)
    }

    @Test("Without a context: no screen, and nothing claimed about whose code it was")
    func noContext() {
        let s = ReportSummary(Samples.hang(seconds: 12), context: nil)
        #expect(s.english == "Thingforge stopped responding for 12.0 s")
        #expect(s.inOwnCode == nil)
    }

    @Test("Frames all in system code")
    func systemCode() {
        let frames = Array(repeating: (Samples.uikit, "UIKitCore", UInt64(0x10)), count: 6)
        #expect(ReportSummary(Samples.hang(frames: frames), context: Samples.context()).inOwnCode == false)
    }

    @Test("Other kinds", arguments: [
        (Diagnostic(kind: .appLaunch, duration: 2.15), "Thingforge took 2.1 s to launch"),
        (Diagnostic(kind: .cpuException, cpuTime: 60), "Thingforge used a lot of processor time (60.0 s of CPU)"),
        (Diagnostic(kind: .diskWriteException), "Thingforge wrote a lot to storage"),
    ])
    func others(_ d: Diagnostic, _ text: String) {
        #expect(ReportSummary(d, context: nil).english == text)
    }

    @Test("The plain-text report has the summary, context and frames")
    func plainText() {
        let report = ProblemReport(diagnostic: Samples.crash(), payloadBegin: nil, payloadEnd: Date(timeIntervalSince1970: 1_796_982_067),
                                   context: Samples.context())
        let text = report.plainText
        #expect(text.hasPrefix("Thingforge quit unexpectedly on Prepare"))
        #expect(text.contains("Signature: \(report.signature.value)"))
        #expect(text.contains("Version: 0.1.0 (42)"))
        #expect(text.contains("Connector: moonraker"))
        #expect(text.contains("0  Forge  11111111-2222-3333-4444-555555555555  +0x1a2b0"))
        #expect(report.fileName == "Thingforge-crash-2026-12-11-\(report.signature.value.prefix(8)).json")
    }
}

@Suite("Daily metrics")
struct MetricsTests {
    @Test("Xcode's simulated metric payload")
    func simulated() throws {
        let m = try #require(MetricSummary(jsonData: try fixture("metrics-simulated.json")))
        #expect(m.appVersion == "1.0")
        #expect(m.appBuild == "1")
        #expect(m.timeToFirstDraw?.total == 140)
        #expect(m.timeToFirstDraw?.buckets.first?.start == 1.0)
        let median = try #require(m.timeToFirstDraw?.percentile(0.5))
        #expect(median > 2.0 && median < 2.01)
        #expect(m.hangTime?.buckets.count == 2)
        #expect(m.peakMemoryBytes == 200_000_000)
        #expect(m.cumulativeCPUTime == 100)
        #expect(m.scrollHitchTimeRatio == 1000)
        #expect(m.foregroundExits.count == 6)
        #expect(m.abnormalForegroundExits == 5)
        #expect(m.backgroundExits["cumulativeMemoryPressureExitCount"] == 1)
        #expect(m.signposts.count == 1)
        let slice = try #require(m.signposts.first)
        #expect(slice.name == "slice.run")
        #expect(slice.category == "slicing")
        #expect(slice.count == 30)
        #expect(slice.cpuTime == 30)
        #expect(slice.averageMemoryBytes == 100_000_000)
        #expect(slice.durations?.total == 30)
    }
}
