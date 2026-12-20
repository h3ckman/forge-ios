// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DGeometry

/// A generator's settings form, read from its manifest: the manifest's groups in order, each
/// with the settings that name it, and nothing the manifest doesn't declare.
struct GeneratorForm: Hashable, Sendable {
    /// One of the manifest's `form.groups`, with its settings.
    struct Group: Hashable, Sendable, Identifiable {
        let id: String
        let title: String
        /// Collapsed under More (`advanced`).
        let isAdvanced: Bool
        let fields: [GeneratorField]
    }

    /// The groups in the manifest's order; settings with no group or an unknown one come last,
    /// in a group with no title.
    let groups: [Group]

    /// Every setting the form shows.
    var fields: [GeneratorField] { groups.flatMap(\.fields) }

    /// The defaults of every setting that has one: the values an editor opens on.
    var defaults: GeneratorValues {
        fields.reduce(into: [:]) { values, field in values[field.id] = field.defaultValue }
    }

    init(groups: [Group]) {
        self.groups = groups
    }

    init(manifest: GeneratorManifest) {
        let root = manifest.value.object ?? [:]
        let settings = root["settings"]?.object ?? [:]
        let required = settings["required"]?.array?.compactMap(\.string) ?? []
        let fields = (settings["properties"]?.object ?? [:]).compactMap { id, schema in
            schema.object.flatMap { GeneratorField(id: id, schema: $0) }
        }
        let declared = (root["form"]?.object?["groups"]?.array ?? []).compactMap(\.object).compactMap { group -> (String, String, Bool)? in
            guard let id = group["id"]?.string, let title = group["title"]?.string else { return nil }
            return (id, title, group["advanced"]?.bool ?? false)
        }
        let ids = Set(declared.map(\.0))
        var groups = declared.map { id, title, advanced in
            Group(id: id, title: title, isAdvanced: advanced,
                  fields: Self.ordered(fields.filter { $0.group == id }, required: required))
        }
        let ungrouped = fields.filter { $0.group.map { !ids.contains($0) } ?? true }
        if !ungrouped.isEmpty {
            groups.append(Group(id: "", title: "", isAdvanced: false, fields: Self.ordered(ungrouped, required: required)))
        }
        self.groups = groups.filter { !$0.fields.isEmpty }
    }

    /// The manifest gives no order within a group (its settings are a JSON object), so: the
    /// required settings in `required`'s order, then the rest by id, and a setting shown only for
    /// another's value right after that one.
    static func ordered(_ fields: [GeneratorField], required: [String]) -> [GeneratorField] {
        let sorted = fields.sorted { a, b in
            switch (required.firstIndex(of: a.id), required.firstIndex(of: b.id)) {
            case let (i?, j?): i < j
            case (_?, nil): true
            case (nil, _?): false
            case (nil, nil): a.id < b.id
            }
        }
        let ids = Set(sorted.map(\.id))
        var result = sorted.filter { field in !field.dependsOn.contains(where: ids.contains) }
        var pending = sorted.filter { field in field.dependsOn.contains(where: ids.contains) }
        while !pending.isEmpty {
            let count = pending.count
            pending.removeAll { field in
                guard let anchor = result.lastIndex(where: { field.dependsOn.contains($0.id) }) else { return false }
                result.insert(field, at: anchor + 1)
                return true
            }
            // Settings that depend on each other in a loop keep their sorted order at the end.
            if pending.count == count {
                result += pending
                pending = []
            }
        }
        return result
    }
}
