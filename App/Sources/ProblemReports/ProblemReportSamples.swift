// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import Foundation

/// Made-up reports for previews, snapshot tests and Settings › Developer's "Add sample
/// problem reports", shaped like MetricKit's: a crash and a hang in Thingforge's own binary.
enum ProblemReportSamples {
    static let appUUID = UUID(uuidString: "5A0F3C1E-8D2B-4E71-9C64-2B7D1E0A9F33")!
    static let uikitUUID = UUID(uuidString: "B6E2A4D8-1C3F-4A5B-8E9D-7F0C2A1B3D4E")!
    /// The app's own binary, as MetricKit names it in a call stack.
    static let appBinary = ProcessInfo.processInfo.processName

    static func payloadJSON(end: Date, app: UUID = appUUID) -> Data {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        let stamp = f.string(from: end)
        func frame(_ uuid: UUID, _ name: String, _ offset: Int, _ sub: String = "") -> String {
            let address = 0x1_0400_0000 + offset
            let subFrames = sub.isEmpty ? "" : #", "subFrames": [\#(sub)]"#
            return #"{"binaryUUID": "\#(uuid.uuidString)", "binaryName": "\#(name)", "offsetIntoBinaryTextSegment": \#(offset), "address": \#(address), "sampleCount": 1\#(subFrames)}"#
        }
        let stack = frame(app, appBinary, 0x2_4f1c, frame(app, appBinary, 0x2_3a08, frame(uikitUUID, "SwiftUI", 0x9_1c40, frame(uikitUUID, "UIKitCore", 0x4_e210))))
        let meta = #""appVersion": "0.1.0", "appBuildVersion": "42", "osVersion": "iPhone OS 27.0 (24A5300a)", "deviceType": "iPhone18,2", "platformArchitecture": "arm64e", "regionFormat": "US""#
        let tree = #"{"callStackPerThread": true, "callStacks": [{"threadAttributed": true, "callStackRootFrames": [\#(stack)]}]}"#
        return Data(#"""
        {"timeStampBegin": "\#(stamp)", "timeStampEnd": "\#(stamp)",
         "crashDiagnostics": [{"version": "1.0.0", "callStackTree": \#(tree),
           "diagnosticMetaData": {\#(meta), "exceptionType": 6, "exceptionCode": 1, "signal": 5, "terminationReason": "Namespace SIGNAL, Code 0x5"}}],
         "hangDiagnostics": [{"version": "1.0.0", "callStackTree": \#(tree),
           "diagnosticMetaData": {\#(meta), "hangDuration": "4.20 sec"}}]}
        """#.utf8)
    }

    static func context(at date: Date, screen: ContextTag = ContextTag("prepare")) -> DiagnosticsContext {
        var c = DiagnosticsContext(capturedAt: date)
        c.setApp(version: "0.1.0", build: "42")
        c.setBinaries(app: appUUID, own: [BinaryImage(name: appBinary, uuid: appUUID)].compactMap { $0 })
        c.setDevice(model: "iPhone18,2", os: "iOS 27.0")
        c.setComponent(ContextTag("orca"), version: "2.5.3")
        c.screen = screen
        c.connector = ContextTag("moonraker")
        return c
    }

    /// The sample crash and hang, as the store keeps them.
    static func reports(end: Date = Date(timeIntervalSince1970: 1_796_982_067)) -> [ProblemReport] {
        guard let payload = DiagnosticPayload(jsonData: payloadJSON(end: end)) else { return [] }
        return payload.diagnostics.map {
            ProblemReport(diagnostic: $0, payloadBegin: payload.timeStampBegin, payloadEnd: payload.timeStampEnd,
                          context: context(at: end.addingTimeInterval(-30)), receivedAt: end.addingTimeInterval(3_600))
        }
    }

    /// Adds the samples to `model`'s store, with the context they'd have had (developer setting).
    static func add(to model: ProblemReports, at date: Date = .now) async {
        await model.store.record(context(at: date.addingTimeInterval(-30)))
        if let payload = DiagnosticPayload(jsonData: payloadJSON(end: date)) { await model.receive(payload) }
    }
}
