// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import Testing
@testable import LiveActivityShared

@Suite struct PrintActivityAttributesTests {
    static let spec = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../spec").standardizedFileURL

    /// Attributes pushed before the look existed still start an activity.
    @Test func olderAttributesDecode() throws {
        let pushed = #"{"info":{"printerName":"Ender","file":"benchy.gcode"}}"#
        let attributes = try JSONDecoder().decode(PrintActivityAttributes.self, from: Data(pushed.utf8))
        #expect(attributes.info == PrintActivityInfo(printerName: "Ender", file: "benchy.gcode"))
        #expect(attributes.look == nil)
    }

    /// Attributes from while the UI overhaul's switch existed carry `usesKitLook`; they still decode.
    @Test func attributesWithTheRetiredSwitchDecode() throws {
        let pushed = #"{"info":{"printerName":"Ender","file":"benchy.gcode"},"look":{"color":"teal"},"usesKitLook":false}"#
        let attributes = try JSONDecoder().decode(PrintActivityAttributes.self, from: Data(pushed.utf8))
        #expect(attributes.look?.identityColor == .teal)
    }

    @Test func roundTrip() throws {
        let attributes = PrintActivityAttributes(info: PrintActivityInfo(printerName: "Ender", file: "benchy.gcode"),
                                                 look: PrintActivityLook(color: "teal", symbol: "cube.fill"))
        let decoded = try JSONDecoder().decode(PrintActivityAttributes.self, from: JSONEncoder().encode(attributes))
        #expect(decoded == attributes)
        #expect(decoded.look?.identityColor == .teal)
    }

    @Test func lookFromATouch() {
        let touch = PersonalTouch(color: .indigo, symbol: "printer.fill", art: nil)
        #expect(PrintActivityLook(touch) == PrintActivityLook(color: "indigo", symbol: "printer.fill"))
        #expect(PrintActivityLook(color: "chartreuse").identityColor == nil)
    }

    /// The example in spec/ is attributes the app reads, and it and the schema agree.
    @Test func specExampleAndSchema() throws {
        let example = try Data(contentsOf: Self.spec.appending(path: "examples/print-activity-attributes.json"))
        let attributes = try JSONDecoder().decode(PrintActivityAttributes.self, from: example)
        #expect(attributes.look?.identityColor == .teal)

        let schema = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.spec.appending(path: "print-activity-state.schema.json")))
        let defs = try #require((schema as? [String: Any])?["$defs"] as? [String: Any])
        let properties = try #require((defs["attributes"] as? [String: Any])?["properties"] as? [String: Any])
        let json = try #require(try JSONSerialization.jsonObject(with: example) as? [String: Any])
        #expect(Set(json.keys).isSubset(of: properties.keys))
        let look = try #require(properties["look"] as? [String: Any])
        let lookProperties = try #require(look["properties"] as? [String: Any])
        let lookJSON = try #require(json["look"] as? [String: Any])
        #expect(Set(lookJSON.keys).isSubset(of: lookProperties.keys))
        let colors = try #require((lookProperties["color"] as? [String: Any])?["enum"] as? [String])
        #expect(Set(colors) == Set(IdentityColor.allCases.map(\.rawValue)))
    }
}
