# Conventions

The rules for forge-ios, for people and agents. [`AGENTS.md`](AGENTS.md) is the front door; this page is the index of rulebooks and holds the repo-wide rules no other page owns. One rule, one place: where another page owns a rule, the line here links it. Cite these as `CONV-n`. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number. Each rule ends with the check that covers it; "Review" means a person looks in the PR. Packages, their kinds and licenses: [`Packages/README.md`](Packages/README.md). Mockups: [`docs/mockups/README.md`](docs/mockups/README.md). A prefix alone means this repo's rulebook; another repo's rules are cited with its name first: "forge DOC-n", as with "forge D-46".

## The rulebooks

| Prefix | Rulebook | Read it when you touch |
|---|---|---|
| `UI` | [`docs/conventions/ui.md`](docs/conventions/ui.md) | a screen, ForgeUI, the Gallery: the index, and how to read the UI rules |
| `UI` | [`docs/conventions/ui-structure.md`](docs/conventions/ui-structure.md) | the same: structure and the shell (1–14, 49, 52) |
| `UI` | [`docs/conventions/ui-presentation.md`](docs/conventions/ui-presentation.md) | the same: presentation and content (15–29, 46, 47, 50, 51, 54) |
| `UI` | [`docs/conventions/ui-style.md`](docs/conventions/ui-style.md) | the same: color, glass, type, motion, accessibility (30–45, 48, 53) |
| `SWIFTUI` | [`docs/conventions/swiftui.md`](docs/conventions/swiftui.md) | SwiftUI code: files, previews, data flow, extending, spellings (1–17) |
| `SWIFTUI` | [`docs/conventions/swiftui-layout.md`](docs/conventions/swiftui-layout.md) | SwiftUI stacks, layout, lists, cards (18–39) |
| `SWIFTUI` | [`docs/conventions/swiftui-navigation.md`](docs/conventions/swiftui-navigation.md) | SwiftUI navigation, toolbars, search, sheets, editing (40–62) |
| `SWIFTUI` | [`docs/conventions/swiftui-style.md`](docs/conventions/swiftui-style.md) | SwiftUI theming, glass, symbols, motion, accessibility (63–87) |
| `SWIFT` | [`docs/conventions/swift.md`](docs/conventions/swift.md) | any `.swift` file or `Package.swift` |
| `TEST` | [`docs/conventions/testing.md`](docs/conventions/testing.md) | tests, snapshots, test plans |
| `DOC` | [`docs/conventions/docs.md`](docs/conventions/docs.md), with forge's shared [doc rules](https://github.com/h3ckman/forge/blob/main/docs/conventions/docs.md) | any `.md` file |

## Repos and architecture
Views get their stores through the environment, never `.shared`: `SWIFT-7`.

### 1. One repo per job
This repo holds the app, its extensions and every Swift package it uses ([`Packages/README.md`](Packages/README.md)). The plan, decisions and shared design live in forge; slicing lives in SlicerKit, and its changes happen there (forge D-02, D-35).
**Check:** Review.

### 2. SlicerKit by published release only
`Forge.xcodeproj` pins one SlicerKit version (`exactVersion`, in the committed `Package.resolved`); the weekly run moves the pin with a tested PR (`weekly.yml` checks, `apple.yml`'s pin job builds, tests and opens it). `Forge-dev.xcworkspace` adds a local `../SlicerKit` for work on both. No submodules.
**Check:** Review of `Package.resolved`.

### 3. Only the app target knows the engine
Everything else sees `any SlicingEngine`; `App/Sources/Slicing/SlicerEngines.swift` is the one file that links them, and the app's seam is `PlateSlicing` ([`features/plate.md`](docs/features/plate.md)). No slicer setting names in app code: they come from the engine's schema or SlicerKit's common settings.
**Check:** `SlicerNeutralLintTests`, with each exception's reason; Review.

### 4. Portable packages stay portable
A portable package uses Foundation and Swift concurrency only, so Android can reuse it (forge D-29). The list is the `portable` job's matrix in `ci.yml` ([`Packages/README.md`](Packages/README.md)).
**Check:** `ci.yml`'s `portable` job builds and tests them on Linux.

### 5. Generated code is never edited by hand
`Tokens.generated.swift` comes from forge's `design/tokens/` through `forge-tokens`; `HubClient`, when it exists, from the hub's `api/openapi.yaml`.
**Check:** CI's *Tokens match forge* job.

## Product
### 6. Use as much or as little as you want
Every tab and feature works alone and in any combination (forge D-36). No printer is needed for Discover, the model viewer, scanning or slicing; every setup step is skippable and asked for when a feature first needs it. Test each feature with the others absent.
**Check:** Review.

### 7. On device and private by default
Every core flow works without the hub, the Mac or a cloud model (forge D-24). Anything that leaves the device is an explicit opt-in, and the UI says so.
**Check:** Review.

### 8. Look around before designing
Before a screen or control, see how other apps do it (Fluidd, Mainsail, Mobileraker, OctoApp, Bambu Handy, OrcaSlicer…) and record what we take in forge `docs/research/ux-landscape.md`.
**Check:** Review.

### 9. Imported models keep their license
A model from Discover keeps its source URL, author and license in `forge.json`; licenses show on cards and exports; No-Derivatives models stay out of Design. No catalogue-site API keys in the app ([`features/discover.md`](docs/features/discover.md), forge D-33).
**Check:** Review; CatalogKit's tests.

## Printers and safety
### 10. Printers through connectors and capabilities
The app holds `any PrinterConnection` and asks for capabilities (`as? any JobControlling`), never a connector type; only `PrinterConnectors` and the printer forms name one (forge D-39). Klipper names stay in the Moonraker connector. Details: [`Packages/PrinterKit/README.md`](Packages/PrinterKit/README.md).
**Check:** Review; `PrinterKitConformance` (`TEST-4`).

### 11. Remote starts go through preflight
A remote start opens the preflight sheet and goes through `PrintStart.uploadAndPrint` with its `Clearance` (forge D-17). The E-stop shows only with `EmergencyStopping` and sends `printer.emergency_stop`, never a queued `M112`. Bambu only through its opt-in LAN Developer Mode; never defeat a vendor's authorization.
**Check:** Review; PrinterKit's tests.

## AI
### 12. A model proposes, the app checks, the person decides
AI features are instruction sets from forge `ai/`, copied into ForgeAI, never prompts in Swift; the app holds `any AIProvider`. The app checks every proposal (`FilledTemplate`); models never write geometry. On device by default; a request leaves the device only with the person's own key, kept in the Keychain ([`features/ai.md`](docs/features/ai.md), forge D-51).
**Check:** Review; each feature's eval set.

## Files, units and words
### 13. The person's files are theirs
Thingforge never moves, renames or deletes a file in the person's folders; it writes only `forge.json` and its own subfolders, in coordinated writes (forge D-12). How the projects root is found and read: [`app/overview.md`](docs/app/overview.md), *Library tab* and *Platform details that bite*.
**Check:** Review; ProjectStore's tests.

### 14. Millimeters and Z-up inside
Object Capture and USD output is Y-up in meters: convert (×1000, rotate −90° about X) before writing STL.
**Check:** CaptureKit's `ScanReadingTests` (a scan read in its own units and converted once).

### 15. Words come from a String Catalog
User-facing text is looked up in a String Catalog, as [`SWIFT-8`](docs/conventions/swift.md#8-the-english-text-is-the-key) says.
**Check:** Review.

## Licensing and hygiene
### 16. SPDX lines and licenses (forge D-23)
Every source file starts with its SPDX line (`Package.swift` on line 2, after the tools version). The repo is AGPL-3.0; the MPL-2.0 packages ([`Packages/README.md`](Packages/README.md)) never contain AGPL-derived code. Check every new dependency, snippet, asset or model against D-23 before it lands; third-party code lives in `third_party/` with its license. The Licenses screen includes each engine package's `NOTICE.md`. SF Symbols only in Apple-platform UI.
**Check:** Review.

### 17. Keep the commercial option open
The app may be sold later (forge D-38): the engine stays behind SlicerKit's ABI, and outside contributions need the CLA ([`CONTRIBUTING.md`](CONTRIBUTING.md)). App Store and TestFlight: [`store/compliance.md`](docs/store/compliance.md).
**Check:** Review.

### 18. No secrets, signing identity or network details
Never commit API keys, APNs keys, Moonraker or Tailscale keys, a Team ID or bundle-ID prefix, tailnet names, LAN ranges, IPs or serial-device IDs. Keys live in the Keychain; signing lives in the gitignored `Config/Signing.local.xcconfig`.
**Check:** `scripts/check.sh` (gitleaks).

### 19. Business detail stays private
Pricing, paid plans, partners, launch timing and legal work live in the private forge-business repo. Name it; never quote it.
**Check:** Review.

### 20. Comments say how it is and why, or nothing
No history, status, plans or "changed from X" in code; those go in commits, issues, plans and decisions. A comment may link the issue or decision behind a non-obvious why.
**Check:** Review.

### 21. No Claude attribution
No `Co-Authored-By: Claude` or similar lines in commits or pull requests.
**Check:** Review.

## Ask first
### 22. What needs Alex first
Ask Alex before anything that moves the printer or starts a print, editing `printer.cfg` or `moonraker.conf` on the real printer, flashing firmware, spending on paid APIs, creating GitHub repos, contacting upstream maintainers, posting anywhere public (Claude drafts, Alex posts; forge D-43), and anything that ships the app to the public: TestFlight, the App Store, store listings, public downloads. Library and asset releases are routine once their tests pass.
**Check:** Review.

## Git, issues and pull requests
### 23. Forge's rules for the work
Issues, branches, pull requests, release notes, docs passes and changes across repos follow forge's session rules ([`worktrees-branches-prs.md`](https://github.com/h3ckman/forge/blob/main/tools/claude/rules/worktrees-branches-prs.md)), D-37 and D-57. The rules below are this repo's only.
**Check:** the `release-note / check` job; Review.

### 24. Required checks
`release-note / check`, a job in `ci.yml`, and `App / required` ([#204](https://github.com/h3ckman/forge-ios/issues/204)), `apple.yml`'s test job, which runs on every push to a pull request into `main`, drafts included, and stops at its first failure ([h3ckman/forge#377](https://github.com/h3ckman/forge/issues/377)). It's skipped, which counts as passing, when the pull request touches no app path ([`.github/app-paths.yml`](.github/app-paths.yml)); a new push cancels the run still going, and a dispatched run doesn't count toward it. A pull request retargeted to `main` runs it on its next push; with nothing to push, close and reopen it. A title or description edit re-runs only `release-note / check`, and `ci.yml`'s other jobs show as skipped until the next push; a change of target branch re-runs all of `ci.yml` (`.github/scripts/ci_edits.py`). PRs into a wave's integration branch don't run it; the wave is tested when its umbrella branch goes to `main`. A pull request opened by the SlicerKit pin job runs no workflow, so that job posts both checks itself, `App / required` only after its own build and tests passed on that commit.
**Check:** the ruleset on `main`.

### 25. Mac CI for pull requests, releases, the weekly run and dispatch
Every Mac job is in `apple.yml` (forge D-70, amended for forge-ios by [h3ckman/forge#377](https://github.com/h3ckman/forge/issues/377)): `ci.yml` (Linux), `apple.yml`, `release.yml` and `weekly.yml` are the only workflow files, and a new job goes into one of them. A pull request into `main` runs the app's tests on the Mac on every push (CONV-24), on GitHub's `xcode-27` runner. Before marking a PR ready, run on the Mac the Apple checks the change touches (the `run-tests` skill, [`.claude/skills/run-tests/SKILL.md`](.claude/skills/run-tests/SKILL.md)) and list each command, its result and the Xcode version in the PR body. A branch with no pull request into `main` runs them by dispatch: `gh workflow run apple.yml --repo h3ckman/forge-ios --ref <branch> -f plan=Forge` (`-f plan=Unit` is enough when it touches no UI path). `main` gets everything, the Gallery's matrix and App size included, in the weekly run on Mondays ([`app/size.md`](docs/app/size.md)); a failed one opens the "Weekly App run failed" issue and is fixed before new work. A release runs the full tests before it uploads ([`guides/testflight.md`](docs/guides/testflight.md)).
**Check:** Review of `.github/workflows/`; `actionlint`; the weekly report's Mac-job line.

### 26. Which test plan CI runs, and in what order
On a pull request that touches no UI path, CI runs the `Unit` plan; otherwise the full `Forge` plan without the Gallery's matrix (`TEST-6`). The UI paths are the `ui` list in [`.github/app-paths.yml`](.github/app-paths.yml). The `skip-snapshots` label also runs `Unit`; only Alex adds it. The `Forge` plan runs in order, the first failure ending the job: its tests without the snapshot suites (the ones `Unit.xctestplan` skips), then the snapshot suites the pull request touches, then the rest; every suite still runs on a passing push ([`.github/scripts/snapshot_suites.py`](.github/scripts/snapshot_suites.py)). A dispatch picks its plan: `-f plan=Forge`, `Unit`, `full` (the default: everything, with the Gallery's matrix, which flakes on CI's runner, [#345](https://github.com/h3ckman/forge-ios/issues/345)) or `none` (with `-f size=true`, the App size report only).
**Check:** `.github/app-paths.yml`; `apple.yml`'s `changes` and `test` jobs.

## Agents
### 27. Find the owner, link it
Find a doc with `rg -l <term> docs`, read its first lines, then open one to three files; the map is [`docs/README.md`](docs/README.md). State a fact once, in its owner, and link it everywhere else.
Sessions follow forge's [session rules](https://github.com/h3ckman/forge/blob/main/tools/claude/rules/coordinating-sessions.md): the Roles table and naming, *Splitting the work*, the limits, *The director*, and the [`start-child`](https://github.com/h3ckman/forge/blob/main/tools/claude/skills/start-child/SKILL.md) skill.
**Check:** Review.

## Done
### 28. Definition of done
Builds and tests pass; previews and snapshots follow `TEST-5`; docs are updated (`docs/`, `docs/roadmap.md`, decisions in forge); no secrets in the diff; license notices intact; forge and SlicerKit version bumps in the PR's release note.
**Check:** `scripts/check.sh`; the PR's checks.
