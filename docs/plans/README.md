# Plans

Plans for work that spans sessions, one file per topic, each with a **Status:** line; start from forge's [plan template](https://github.com/h3ckman/forge/blob/main/docs/templates/plan.md). When the work lands, move what lasts into a kept-current doc or a decision, add an **Outcome:** line, and `git mv` the plan to `done/`. Plans are kept, never deleted (D-46).

## In progress
- [`create-camera.md`](create-camera.md): Create's camera and depth ([#142](https://github.com/h3ckman/forge-ios/issues/142)).
- [`gallery-capture.md`](gallery-capture.md): camera, depth and AR in the Gallery and the kit ([#233](https://github.com/h3ckman/forge-ios/issues/233)).

## Proposed
- [`ios-testing.md`](ios-testing.md): how we harden the snapshot tests, Xcode's MCP server as a second lane, and what's deferred ([#353](https://github.com/h3ckman/forge-ios/issues/353)).

## Done
- [`done/ship-checks.md`](done/ship-checks.md): the UI overhaul's last gate: an accessibility audit with contrast, a stricter snapshot check, and deterministic UI tests ([#432](https://github.com/h3ckman/forge-ios/issues/432)).
- [`done/rulebooks-split.md`](done/rulebooks-split.md): short rulebooks plus reference docs, patterns that load what a task needs, how-tos as skills, and the one-line `CLAUDE.md` ([#439](https://github.com/h3ckman/forge-ios/issues/439)).
- [`done/snapshot-testing-library.md`](done/snapshot-testing-library.md): not taken; snapshot tests on swift-snapshot-testing ([#209](https://github.com/h3ckman/forge-ios/issues/209)).
- [`done/agent-docs.md`](done/agent-docs.md): an agent front door, rulebooks in `docs/conventions/`, and a docs regroup ([#297](https://github.com/h3ckman/forge-ios/issues/297)).
- [`done/claude-config.md`](done/claude-config.md): superseded by forge's plan, which did the work ([#297](https://github.com/h3ckman/forge-ios/issues/297), part 2).
- [`done/navigation-rework.md`](done/navigation-rework.md), [`done/navigation-build.md`](done/navigation-build.md) and [`done/navigation-rework-mockups.md`](done/navigation-rework-mockups.md): five tabs, Library, Search and Create's two goals ([#119](https://github.com/h3ckman/forge-ios/issues/119)).
- [`done/create-library-polish.md`](done/create-library-polish.md): polish from device testing ([#227](https://github.com/h3ckman/forge-ios/issues/227)).
- [`done/mockups-in-repo.md`](done/mockups-in-repo.md): design mockups as HTML in the repo ([#129](https://github.com/h3ckman/forge-ios/issues/129)).
- [`done/card-paradigm.md`](done/card-paradigm.md): superseded by Apple's two containers ([#246](https://github.com/h3ckman/forge-ios/issues/246)).
- [`done/gallery-0b-cleanup.md`](done/gallery-0b-cleanup.md): one way to extend native controls across the kit ([#240](https://github.com/h3ckman/forge-ios/issues/240)).
- [`done/library-browser.md`](done/library-browser.md): Library as a file browser ([#211](https://github.com/h3ckman/forge-ios/issues/211)).
- [`done/fast-snapshots.md`](done/fast-snapshots.md): snapshot tests that cost seconds per screen ([#199](https://github.com/h3ckman/forge-ios/issues/199)).
- [`done/first-launch.md`](done/first-launch.md): a shorter first launch ([#196](https://github.com/h3ckman/forge-ios/issues/196)).
- [`done/printerkit-connectors.md`](done/printerkit-connectors.md): PrinterKit's connectors.
