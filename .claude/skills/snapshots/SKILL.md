---
name: snapshots
description: Add a screen's snapshot tests in forge-ios, record their references, and read or accept a failed snapshot. Use when a screen is new or its look changes on purpose, or when a snapshot test fails.
---
How the snapshots are drawn, which layouts a screen takes, how they wait and what CI keeps: [`docs/ui/snapshot-tests.md`](../../../docs/ui/snapshot-tests.md). The rules: TEST-5 to TEST-7 in [`docs/conventions/testing.md`](../../../docs/conventions/testing.md). Run the tests with the `run-tests` skill.

## Add a screen
1. Build its data in the test (a fixture, a preview store, or an awaited `load()`).
2. `@Test(arguments: [Snapshot.Layout.compact, .compactAX])`, plus the layouts its branches need (`.compactDark`, `.expanded`), then `Snapshot.assert(try await AppSnapshot.render(view, in: layout), named: "<screen>-\(layout.name)")`. `AppSnapshot` (`App/Tests/AppSnapshot.swift`) draws in a window tinted with the app's AccentColor and sets the layout class and text size, so what UIKit draws takes the app's color, not iOS's blue.
3. Run it once to record the references, look at each, and commit them.
4. Add the suite to `Unit.xctestplan`'s `skippedTests`: pull requests that touch no UI run without the snapshot suites ([TEST-6](../../../docs/conventions/testing.md#6-a-snapshot-suite-is-skipped-in-the-unit-plan)).

## Read and accept a failure
1. A failed snapshot writes `<name>.failed.png` beside its reference in `Snapshots/`. Open it next to the reference and find what changed.
2. If the change is intended, copy it over the reference, look at it again, and commit it.
3. Never re-record blind (deleting references and running again): that accepts whatever the run drew, a missing alert included.
4. References are recorded on the iPhone 18 Pro Max simulator with Xcode 27.2, the same as CI, so a picture from another device or Xcode fails them.
