# Agent guide: forge-ios

Thingforge for iPhone and iPad: SwiftUI, Xcode 27, iOS 27, Swift 6. This file is the start for every agent, and for people too. The plan and decisions for every Forge repo live in [forge](https://github.com/h3ckman/forge) (`docs/`, decisions `D-nn`); clone it beside this repo as `../forge`, with `../SlicerKit` when you need it. Read them by path; changes there run in a session there.

## Start here
1. This file, then [`CONVENTIONS.md`](CONVENTIONS.md): the repo's rules and the index of rulebooks.
2. The rulebook for what you touch:
   - a screen, ForgeUI or the Gallery: [`docs/conventions/ui.md`](docs/conventions/ui.md) and [`swiftui.md`](docs/conventions/swiftui.md);
   - any Swift: [`docs/conventions/swift.md`](docs/conventions/swift.md);
   - tests: [`docs/conventions/testing.md`](docs/conventions/testing.md);
   - docs: [`docs/conventions/docs.md`](docs/conventions/docs.md).
3. Find a doc as `CONV-27` says, starting from the map in [`docs/README.md`](docs/README.md).
4. Your task's issue and its plan in [`docs/plans/`](docs/plans/README.md), or forge's.

## Hard rules
- **Ask Alex first** for anything on the list in `CONV-22`: the printer, firmware, paid APIs, new repos, anything public or shipped to the public.
- **Never weaken a check.** `scripts/check.sh`, `scripts/check.repo.sh` and `.githooks/` come from forge; fix what they report.
- **Nothing secret in git:** `CONV-18`.
- **Licenses:** an SPDX line first; MPL-2.0 packages never take AGPL code (`CONV-16`).
- **No Claude attribution** in commits or pull requests (`CONV-21`).

## Where things live
| What | Where |
|---|---|
| The repo's rules, the rulebooks | [`CONVENTIONS.md`](CONVENTIONS.md), [`docs/conventions/`](docs/conventions/ui.md) |
| The whole app: overview, navigation, system surfaces, files, size | [`docs/app/`](docs/app/overview.md) |
| Each feature: Discover, Create, the Workspace, AI | [`docs/features/`](docs/features/discover.md) |
| The kit, the Gallery, snapshot tests | [`docs/ui/`](docs/ui/gallery.md) |
| How-tos, App Store material | [`docs/guides/`](docs/guides/testflight.md), [`docs/store/`](docs/store/README.md) |
| What's next, plans, frozen reports | [`docs/roadmap.md`](docs/roadmap.md), [`docs/plans/`](docs/plans/README.md), `docs/reports/` |
| Packages, their kinds and licenses | [`Packages/README.md`](Packages/README.md) |
| The app's code | `App/Sources` (the `Forge` target), `App/Tests`, `Extensions/ForgeWidgets`; the Gallery in `Gallery/` |
| Schemas and examples | `spec/` |
| Decisions, doc templates | forge `docs/decisions/`, forge `docs/templates/` |

The project uses synchronized folders: adding, moving or deleting a file under `App/`, `Extensions/` or `Gallery/` never edits `project.pbxproj`. Edit the project only for targets, build settings, packages and schemes; shared settings go in `Config/Base.xcconfig`.

## Build
`Forge.xcodeproj` opens straight from a clone. Simulator builds need no signing; for a device, copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig`.

```bash
xcodebuild -project Forge.xcodeproj -scheme Forge -destination 'generic/platform=iOS Simulator' build
```

Tests, package tests and the repo check: [`docs/conventions/testing.md`](docs/conventions/testing.md), *Commands*. The Gallery: [`docs/ui/gallery.md`](docs/ui/gallery.md).

## Done means
`CONV-28` in [`CONVENTIONS.md`](CONVENTIONS.md), and `scripts/check.sh` passing.
