// SPDX-License-Identifier: AGPL-3.0-only

/// What a plate's switch to another slicer couldn't keep as it was.
struct SlicerChange: Sendable, Equatable {
    struct Replacement: Sendable, Hashable {
        enum Kind: Sendable, Hashable { case printer, process, filament }

        var kind: Kind
        var from: String
        /// Nil when the new slicer has nothing that fits, so the plate asks for one.
        var to: String?

        /// With the names the plate shows; nil when they read the same.
        var asShown: Replacement? {
            let shown = Replacement(kind: kind, from: ProfileChoice.shortName(from), to: to.map(ProfileChoice.shortName))
            return shown.from == shown.to ? nil : shown
        }
    }

    /// The new slicer's name.
    var slicer: String
    var replacements: [Replacement] = []
    /// Settings of the old slicer's own, which mean nothing to the new one.
    var droppedSettings: [String] = []

    var isEmpty: Bool { replacements.isEmpty && droppedSettings.isEmpty }
}

/// The slicer's estimate for a plate, over what the app may use. Bytes. A slice ends with it before
/// it starts, unless its request says to go on.
struct MemoryWarning: Error, Sendable, Hashable, Identifiable {
    var needed: Int64
    var available: Int64
    var id: Self { self }
}
