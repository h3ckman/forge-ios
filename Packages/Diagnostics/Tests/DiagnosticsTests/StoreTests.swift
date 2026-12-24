// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import Diagnostics

@Suite("Report store")
struct StoreTests {
    private func store(_ limits: RetentionLimits = .standard) -> ReportStore {
        ReportStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("diag-\(UUID().uuidString)"), limits: limits)
    }

    private func payload(_ diagnostics: [Diagnostic], end: Date) -> DiagnosticPayload {
        var json: [String: JSONValue] = ["timeStampEnd": .string(Self.stamp(end)), "timeStampBegin": .string(Self.stamp(end))]
        for d in diagnostics {
            var list = json[d.kind.payloadKey]?.array ?? []
            list.append(Self.json(d))
            json[d.kind.payloadKey] = .array(list)
        }
        return DiagnosticPayload(json: .object(json))!
    }

    static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return f.string(from: date)
    }

    /// A diagnostic as MetricKit would write it.
    static func json(_ d: Diagnostic) -> JSONValue {
        func frame(_ f: Frame) -> JSONValue {
            var o: [String: JSONValue] = [:]
            if let u = f.binaryUUID { o["binaryUUID"] = .string(u.uuidString) }
            if let n = f.binaryName { o["binaryName"] = .string(n) }
            if let a = f.address { o["address"] = .uint(a) }
            if let off = f.offsetIntoBinaryTextSegment { o["offsetIntoBinaryTextSegment"] = .uint(off) }
            if !f.subFrames.isEmpty { o["subFrames"] = .array(f.subFrames.map(frame)) }
            return .object(o)
        }
        var meta: [String: JSONValue] = ["appBuildVersion": .string(d.metadata.appBuild ?? ""), "appVersion": .string(d.metadata.appVersion ?? "")]
        if let s = d.signal { meta["signal"] = .int(Int64(s)) }
        if let e = d.exceptionType { meta["exceptionType"] = .int(Int64(e)) }
        if let h = d.duration { meta["hangDuration"] = .string("\(h) sec") }
        return .object([
            "diagnosticMetaData": .object(meta),
            "callStackTree": .object(["callStackPerThread": .bool(true), "callStacks": .array(d.callStackTree.callStacks.map {
                .object(["threadAttributed": .bool($0.threadAttributed ?? false), "callStackRootFrames": .array($0.rootFrames.map(frame))])
            })]),
        ])
    }

    @Test("Reports are kept with the context of their time, once, newest first")
    func addAndDedupe() async throws {
        let s = store()
        let crashTime = Date(timeIntervalSince1970: 1_796_982_067)
        await s.record(Samples.context(screen: ContextTag("discover"), at: crashTime - 600))
        await s.record(Samples.context(screen: ContextTag("prepare"), at: crashTime - 60))
        // The report arrives at the next launch, on another screen.
        await s.record(Samples.context(screen: ContextTag("printer"), at: crashTime + 3_600))

        let p = payload([Samples.hang(), Samples.crash()], end: crashTime)
        let added = try await s.add(p, receivedAt: crashTime + 3_700)
        #expect(added.count == 2)
        #expect(added.allSatisfy { $0.context?.screen == ContextTag("prepare") })
        #expect(added.first { $0.diagnostic.kind == .hang }?.summary.english == "Thingforge stopped responding for 4.2 s on Prepare")

        // MetricKit delivers it again (pastDiagnosticPayloads): nothing new.
        #expect(try await s.add(p, receivedAt: crashTime + 3_800).isEmpty)
        #expect(await s.reports().count == 2)

        let later = payload([Samples.hang(seconds: 8)], end: crashTime + 7_200)
        _ = try await s.add(later, receivedAt: crashTime + 7_300)
        let all = await s.reports()
        #expect(all.count == 3)
        #expect(all.first?.diagnostic.duration == 8)
        // Same frames, so the same problem.
        #expect(all.first?.signature == all.last { $0.diagnostic.kind == .hang }?.signature)
    }

    @Test("Reports that arrive in the same second keep one order: newest first, then by id")
    func sameSecondOrder() async throws {
        let s = store()
        let end = Date(timeIntervalSince1970: 1_796_982_067)
        // Six at once, so the folder's own listing order is very unlikely to match by chance.
        let p = payload((1...6).map { Samples.hang(seconds: Double($0)) }, end: end)
        let added = try await s.add(p, receivedAt: end + 100)
        #expect(added.count == 6)
        let ids = await s.reports().map(\.id)
        #expect(ids == ids.sorted())
    }

    @Test("Seen, sent, delete one, delete all")
    func edits() async throws {
        let s = store()
        // A receipt time with milliseconds, which the stored dates round away.
        let added = try await s.add(payload([Samples.hang(), Samples.crash()], end: .now), receivedAt: Date(timeIntervalSince1970: 1_796_982_067.123))
        var first = try #require(added.first)
        first.seen = true
        first.sentAt = .now
        try await s.update(first)
        #expect(await s.report(id: first.id)?.seen == true)
        #expect(await s.report(id: first.id)?.sentAt != nil)
        #expect(await s.reports().count == 2)
        await s.delete(id: first.id)
        #expect(await s.reports().map(\.id) == [added[1].id])
        try await s.add(try #require(MetricSummary(jsonData: try fixture("metrics-simulated.json"))))
        await s.deleteAll()
        #expect(await s.reports().isEmpty)
        #expect(await s.metrics().isEmpty)
        // The context survives Delete All: it describes the app, not a problem.
        await s.record(Samples.context())
        await s.deleteAll()
        #expect(await s.contextTimeline().entries.count == 1)
    }

    @Test("Retention: older than 30 days goes first, then the oldest past 10 MB")
    func retention() async throws {
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let s = store(RetentionLimits(maxAge: 30 * 86_400, maxBytes: 12_000))
        for day in [40, 31, 20, 10, 5, 1] {
            let d = Samples.hang(seconds: Double(day))
            _ = try await s.add(payload([d], end: now - Double(day) * 86_400), receivedAt: now - Double(day) * 86_400)
        }
        await s.prune(now: now)
        let left = await s.reports()
        #expect(!left.contains { [40, 31].contains($0.diagnostic.duration) })
        #expect(left.allSatisfy { now.timeIntervalSince($0.receivedAt) <= 30 * 86_400 })
        #expect(await s.usedBytes() <= 12_000)
        // What's left is the newest.
        #expect(left.first?.diagnostic.duration == 1)
        if left.count < 4 { #expect(!left.contains { $0.diagnostic.duration == 20 }) }
    }

    @Test("A report file that can't be read is skipped, not fatal")
    func unreadableFile() async throws {
        let s = store()
        _ = try await s.add(payload([Samples.hang()], end: .now))
        let folder = s.directory.appendingPathComponent("reports")
        try Data("garbage".utf8).write(to: folder.appendingPathComponent("1_broken.json"))
        try Data("x".utf8).write(to: folder.appendingPathComponent("notes.txt"))
        #expect(await s.reports().count == 1)
    }

    @Test("Metrics for the same day replace each other")
    func metrics() async throws {
        let s = store()
        let m = try #require(MetricSummary(jsonData: try fixture("metrics-simulated.json")))
        try await s.add(m)
        try await s.add(m)
        #expect(await s.metrics().count == 1)
    }
}
