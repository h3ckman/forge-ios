---
name: gallery-entry
description: Add an entry to forge-ios's Gallery - a native control or a ForgeUI kit piece, drawn on its stage with the rules it cites and its snapshots. Use when a screen needs a piece the kit lacks (UI-2), or a native control gets a Gallery page.
---
What the Gallery is, its registry, themes and matrix: [`docs/ui/gallery.md`](../../../docs/ui/gallery.md). The UI rules an entry cites: [`docs/conventions/ui.md`](../../../docs/conventions/ui.md). Run the tests with the `run-tests` skill, and record the pictures with the `snapshots` skill.

1. Native: add a `static let` `GalleryEntry` to its group's file in `Gallery/Sources/Entries/Native/` and put it in the group's `all`. A family that would crowd its group's file gets a file and an enum of its own, added to `Registry.all` beside its group (`Effects.swift` and `ChartComposites.swift`; an effect's Metal shaders sit in a folder beside it). Kit: add the piece to `Packages/ForgeUI/Sources/ForgeUI/Kit/` first, then its entry in `Gallery/Sources/Entries/Kit/`.
2. Draw it as a `private struct` view taking the `EntryContext`. A native entry is never restyled beyond what the theme sets (rule 1): never set its tint, fonts or colors. A form or list uses `stage: .fill` and gets its height on the stage from `formsStageHeight(_:)`; leave its insets and background to iOS.
3. Something that presents (a sheet, alert, popover) uses `stage: .screen`, keeps a button on the stage that presents it, and also presents on appearing when `\.presentsOnAppear` is true (the stage and snapshots, not cards).
4. Cite at least one rule. Run the Gallery's tests: `RegistryTests` checks ids, rules, variants and states; the snapshot suite records the new entry's pictures on its first run. Look at each and commit them.
