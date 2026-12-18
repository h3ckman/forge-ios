# Gallery looks

Status: in use. It took the pictures for the Phase 0 finish's area-by-area visual pass, which ended in the design baseline signed off on 2026-12-18 ([h3ckman/forge-ios#326](https://github.com/h3ckman/forge-ios/issues/326)).

Pictures of the Gallery as it really draws: any entry or scene, in any variant and state, on iPhone or iPad, in Light or Dark, at any text size, with Increase Contrast, Reduce Transparency or right to left, and contact sheets of a whole area. The Gallery runs in simulators of this tool's own and opens straight on what's asked with its launch flags ([`docs/ui/gallery.md`](../../docs/ui/gallery.md#launch-flags)); the device's own settings are set with `xcrun simctl`, so iOS draws bars, glass and presentations as a person sees them. Nothing here draws offscreen, unlike the snapshot tests and `tools/contact-sheets`.

Pictures and sheets go to `<temp>/gallery-looks/<area>/<commit>/` (`<temp>` is `getconf DARWIN_USER_TEMP_DIR`, the same inside and outside Claude Code's sandbox), never into the repo. They show what the Gallery draws, which may include Apple's UI, so they stay private, off GitHub, unless Alex says otherwise. He did once: the design baseline's showcase, the [`design/baseline` pre-release](https://github.com/h3ckman/forge-ios/releases/tag/design%2Fbaseline) and [`docs/reports/2026-12-18-gallery-baseline.md`](../../docs/reports/2026-12-18-gallery-baseline.md), is published on his call ("Publish it", 2026-12-18).

## Setting up
Once per Mac, create the simulators (iOS 27.2), named for this tool so no other session's are touched; `--helpers 2` adds two more iPhone 18 Pro Max (`Looks iPhone 18 Pro Max 2` and `3`), the same device type, which share the iPhone's looks so an area takes a third of the time:
```bash
tools/gallery-looks/looks.py create --helpers 2
```
`delete` removes them all when the work is done.

| Key | Simulator | Window | Class |
|---|---|---|---|
| `iphone` | Looks iPhone 18 Pro Max (and its helpers) | 440 pt, portrait | compact |
| `ipad-medium` | Looks iPad Pro 11 | 834 pt, portrait | regular size class, medium layout class |
| `ipad-regular` | Looks iPad Pro 13 | 1032 pt, portrait | regular size class, expanded layout class |

## Building and installing
The script never runs `xcodebuild`: inside a script it would run in Claude Code's sandbox, where the Metal toolchain's lookup (its asset query) can fail. It prints the one plain command to run outside the sandbox; run that as a plain command (in the background in Claude Code), then install:
```bash
tools/gallery-looks/looks.py build
```
```bash
tools/gallery-looks/looks.py install
```
`install` boots the simulators and installs the built `Gallery.app` on each, without building again, and records the last commit that changed what the Gallery is built from (`Gallery`, `Packages`, the project, `Config`, `TestSupport`), and whether those had uncommitted changes. Every picture names that commit, `+dirty` when there were changes, and the script warns when the sources have moved since. So build, install and capture from the same sources. Each simulator keeps its own record, so two builds can be installed side by side (say, the integration branch on one iPhone and a fix branch on the rest), and each picture names its own simulator's build.

**Two builds at once:** `install --only "<simulator>"` installs on one simulator (`--app <Gallery.app> --commit <sha>` installs one built elsewhere, such as a scratch build, and labels its pictures with that commit), `area … --devices iphone` takes only that device's looks, and `merge <folder> <into>` moves one folder's looks into another, replacing frames of the same name, then lays the sheets out again. So a re-take at a new head can run on a free simulator while a longer run goes on elsewhere, in a folder of its own.

**Sharing a simulator:** `reserve "Looks iPhone 18 Pro Max"` sets a simulator aside while someone looks at it live; captures, installs and `reset` leave it alone until `release` gives it back (`release --all` for every one). A capture needs at least one free simulator of each device it draws on. The Gallery stays installed, so anyone can look at it live there (Simulator, or the Simulator tools).

## Capturing
An area at the area matrix, with its sheets, is one command; `--dry-run` lists the looks first:
```bash
tools/gallery-looks/looks.py area glassAndOverlays
```
The area is one or more registry groups (`looks.py list` prints them; `area presentations navigation` is one area) or `--entries <id> …`. The matrix:
1. **Default:** each entry's default variant and state on iPhone in Light and Dark, iPad medium in Dark, iPad regular in Light, at Large.
2. **Text size:** the same on iPhone at XXXL and AX5, in Dark.
3. **Variants and states:** every other variant and state on iPhone in Light at Large.
4. **Glass checks** (on by default for `glassAndOverlays`, `--glass-checks` elsewhere): Reduce Transparency on, Increase Contrast on, and both, each over the five backdrops (plain, grouped, photo, dark photo, busy texture), on iPhone in Light and Dark (rule 33). A whole-screen entry running live has no stage for a backdrop, so it's taken once per setting. One sheet per setting.
5. **Right to left:** a spot check of the area's first three entries, or the ones `--rtl <id> …` names.

`--ipad-both` draws each iPad in Light and Dark in part 1, and `--ipad-variants` adds part 3 on both iPads for entries that branch at the regular width (where sheets, popovers and split views adapt). A variant or entry for one platform is drawn on that platform. Whole-screen entries run live, as Try It runs them (`--no-try-it` shows the stage's picture instead); scenes run full screen. Glass & overlays is about 980 looks: every simulator works at once, and the iPhone's looks are shared with its helpers.

Any other look is `capture`:
```bash
tools/gallery-looks/looks.py capture --entries native.glass-effect --device iphone ipad-medium ipad-regular --appearance light dark --sheets
```
It takes `--group` or `--entries`, and `--variant`, `--state` (or `--all-variants`, `--all-states`), `--device`, `--appearance`, `--text-size` (the Gallery's names: `large`, `xxxLarge`, `accessibility5`…), `--backdrop`, `--theme system`, `--contrast`, `--reduce-transparency`, `--rtl`, `--try-it`, `--step` for a scene, and `--launch-arg '-key value'` (repeatable) for any other launch argument, such as a scratch build's own; it goes into the picture's name and label. `--name` names the output folder and `--part` the sheet the pictures go on.

Each picture is named for its look (`<entry>--<variant>--<state>--<device>--<appearance>--<size>[--settings]`), and `manifest.json` beside it lists every look with its label and commit. `sheets <folder>` lays a folder out again: one sheet per part, a row per entry, every frame labeled with the entry, variant, state, device and width, appearance, theme, text size, settings and commit. It reuses `tools/contact-sheets/sheets.py`'s frame and sheet layout.

**Checking a folder:** a frame that's one flat color between the status bar and the home indicator is a launch frame, not the Gallery; the capture keeps trying past it, and `blanks <folder>` lists any left, with the looks where the Gallery quit (the script checks it's still running after each picture, and such a frame is labeled THE GALLERY QUIT). `retake <folder> <file> … [--blanks]` takes some looks again on the installed build and lays the sheets out again; each frame keeps the commit it was taken at, and a sheet's title names every commit on it.

`reset` puts every Looks simulator back to Light, Large, standard contrast and Reduce Transparency off; run it before handing a simulator to someone.

## How each setting gets there
| Setting | Route |
|---|---|
| Appearance, text size, Increase Contrast | `xcrun simctl ui <device> appearance / content_size / increase_contrast` |
| Reduce Transparency | `simctl ui` has no option, so `simctl spawn <device> defaults write com.apple.Accessibility EnhancedBackgroundContrastEnabled -bool YES`, which iOS reads at the next launch (the script relaunches for every picture). The script reads the value back and stops if it didn't take. Checked: glass turns opaque. |
| Right to left, theme | Tune's own switches (`-environment.direction rightToLeft`, `-environment.theme system`) |
| Entry, variant, state, backdrop, Try It, a scene's step | The Gallery's launch flags |

Every launch also pins Tune's other switches to the device (`-environment.<key> <value>`, launch-only), turns off the Gallery's own tips (`-GalleryHideTips`) and sets Try It's default style, so whatever someone tried live never leaks into a picture. After launching, the script waits (`--settle`, 2 s) and then takes pictures until two in a row match, so a first launch or a presentation still arriving is never caught halfway; an entry that never stops moving keeps the last of four.

## Limits
- **Landscape:** iPadOS doesn't let an app or `simctl` turn a resizable window, so every picture is portrait. A landscape iPad (1376 pt, the large layout class) is by hand: Simulator's Device › Rotate, or the Simulator tools.
- **Live behavior** (sheets between detents, open menus, pressed states, scroll edges, glass over scrolling content) needs a hand on the device: the Simulator tools. The script captures first frames only.
- **Steps:** only the First Launch scene takes `--step` (`welcome`, `notifications`, `library`). Another scene takes one by reading `\.sceneLaunchStep` on appearing.
- **Bold Text and Reduce Motion** aren't set; the device's stay as they are.
