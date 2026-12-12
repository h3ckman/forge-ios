// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import Diagnostics

@Suite("Context privacy")
struct ContextTests {
    /// What must never reach a report: file and project names, paths, printer names and
    /// addresses, keys, email addresses, and typed text.
    static let personal = [
        "Benchy v3 final.stl", "/var/mobile/Containers/Data/Application/X/Documents/Dragon.3mf",
        "Alex's Ender 3", "192.168.1.20", "http://ender.local:7125", "fe80::1", "alex@example.com",
        "sk-ant-api03-abcdefghijklmnop", "moonraker key " + "=" + " not-a-real-key", "my secret note",
        "file:///private/var/mobile/Library/Mobile%20Documents/", "iPhone OS 27; DROP TABLE",
    ]

    @Test("Every free-text setter refuses names, paths, addresses and keys")
    func settersRefusePersonalText() throws {
        for text in Self.personal {
            var c = DiagnosticsContext()
            c.setApp(version: text, build: text)
            c.setDevice(model: text, os: text)
            c.setComponent(ContextTag("slicerkit"), version: text)
            #expect(c.appVersion == nil && c.appBuild == nil && c.deviceModel == nil && c.osVersion == nil, "\(text)")
            #expect(c.components["slicerkit"] == nil, "\(text)")
            let json = String(decoding: try JSONEncoder().encode(c), as: UTF8.self)
            #expect(!json.contains(text), "\(text)")
        }
    }

    @Test("A full context encodes nothing personal and only known keys")
    func encodedContext() throws {
        var c = Samples.context()
        c.setComponent(ContextTag("slicerkit"), version: "0.1.2")
        c.setSwitch(ContextTag("ai.on_device"), true)
        c.demoMode = true
        let data = try JSONEncoder().encode(c)
        let json = String(decoding: data, as: UTF8.self)
        for text in Self.personal { #expect(!json.contains(text)) }
        let keys = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any]).keys
        #expect(Set(keys).isSubset(of: [
            "appVersion", "appBuild", "appBinaryUUID", "ownBinaries", "components", "deviceModel", "osVersion",
            "screen", "connector", "switches", "demoMode", "capturedAt",
        ]))
    }

    @Test("Reading back goes through the same checks: a hand-edited file can't bring text in")
    func decodingChecks() throws {
        let edited = """
        {"appVersion":"Alex's build","appBuild":"42","deviceModel":"192.168.1.20","osVersion":"iOS 27.0",
         "screen":"Benchy.stl","connector":"moonraker","components":{"slicerkit":"0.1.2","Ender 3":"1.0"},
         "switches":{"ai":true,"/Users/alex":true},"ownBinaries":[{"name":"Forge","uuid":"11111111-2222-3333-4444-555555555555"}],
         "demoMode":true,"capturedAt":0}
        """
        let c = try JSONDecoder().decode(DiagnosticsContext.self, from: Data(edited.utf8))
        #expect(c.appVersion == nil)
        #expect(c.appBuild == "42")
        #expect(c.deviceModel == nil)
        #expect(c.osVersion == "iOS 27.0")
        #expect(c.screen == nil)
        #expect(c.connector == ContextTag("moonraker"))
        #expect(c.components == ["slicerkit": "0.1.2"])
        #expect(c.switches == ["ai": true])
        #expect(c.ownBinaries.map(\.name) == ["Forge"])
        #expect(c.demoMode)
    }

    @Test("The shapes we accept", arguments: [
        ("0.1.0", true), ("42", true), ("2.5.3-beta.1+7", true), ("v", false), ("1 2", false), (String(repeating: "1", count: 40), false),
        ("192.168.1.20", false), ("sk-ant-api03", false), ("1..2", false), ("1.2-My Printer", false),
    ])
    func versions(_ text: String, _ ok: Bool) {
        #expect((ContextValues.version(text) != nil) == ok)
    }

    @Test("Device models and OS versions", arguments: [
        ("iPhone18,2", true), ("iPad16,3", true), ("Mac15,6", true), ("arm64", true), ("Alex's iPhone", false), ("iPhone", false),
    ])
    func models(_ text: String, _ ok: Bool) {
        #expect((ContextValues.deviceModel(text) != nil) == ok)
    }

    @Test("Tags")
    func tags() {
        #expect(ContextTag(checking: "printer.doctor") != nil)
        #expect(ContextTag(checking: "Prepare") == nil)
        #expect(ContextTag(checking: "my file") == nil)
        #expect(ContextTag(checking: "") == nil)
        #expect(ContextTag(checking: ".hidden") == nil)
    }

    @Test("A report is matched with the context of its time and build")
    func timeline() {
        let t0 = Date(timeIntervalSince1970: 1_000)
        var timeline = ContextTimeline()
        timeline.record(Samples.context(screen: ContextTag("discover"), at: t0, build: "41"))
        timeline.record(Samples.context(screen: ContextTag("prepare"), at: t0 + 100))
        timeline.record(Samples.context(screen: ContextTag("printer"), at: t0 + 200))
        // Unchanged except the time: not recorded again.
        timeline.record(Samples.context(screen: ContextTag("printer"), at: t0 + 300))
        #expect(timeline.entries.count == 3)
        #expect(timeline.context(at: t0 + 150, build: "42")?.screen == ContextTag("prepare"))
        #expect(timeline.context(at: t0 + 50, build: "41")?.screen == ContextTag("discover"))
        #expect(timeline.context(at: t0 + 50, build: "42")?.screen == ContextTag("prepare"))
        #expect(timeline.context(at: nil, build: "42")?.screen == ContextTag("printer"))
        #expect(timeline.context(at: t0, build: "99") == nil)
        for i in 0..<100 { timeline.record(Samples.context(screen: i.isMultiple(of: 2) ? ContextTag("a") : ContextTag("b"), at: t0 + 1_000 + Double(i))) }
        #expect(timeline.entries.count == ContextTimeline.capacity)
    }
}
