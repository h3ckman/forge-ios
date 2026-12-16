# Contact sheets

Status: in use, for design baseline reports (`docs/reports/<date>-phase-0-baseline.md` is the first).

Contact sheets of the Gallery and the app at one commit: one sheet per Gallery section with each entry's default variant and state on iPhone and iPad in Light and Dark, one sheet per section at the largest text size for the entries whose layout changes there, and one of the app's screens. Every frame is labeled under it with the entry, variant, class and appearance.

The pictures are the committed snapshot references ([`docs/ui/snapshot-tests.md`](../../docs/ui/snapshot-tests.md)), each entry's default variant and state only; the other variants and states are in the references themselves. The matrix doesn't commit iPad in Dark, iPad in Light for entries that don't branch at the regular width, or the accessibility sizes, so `ContactSheetRenderTests` draws those from the same commit; their frames say "rendered for the report, not a test reference". Every column names its theme: the matrix draws iPhone in Light under the System theme and everything else under Thingforge's.

`sheets.py` refuses to run when the snapshot references have uncommitted changes, when the rendered pictures come from another commit, or when the rendered folder is missing a picture or holds one this run didn't draw.

## Making them
Run from the repo root, on a commit whose snapshot tests pass.

1. Draw the pictures the matrix doesn't commit into an empty folder, naming the commit (outside Claude Code's sandbox, like any `xcodebuild` with an environment prefix):
   ```bash
   TEST_RUNNER_CONTACT_SHEETS_OUT=$TMPDIR/contact-sheets/rendered TEST_RUNNER_CONTACT_SHEETS_COMMIT=$(git rev-parse HEAD) xcodebuild test -project Forge.xcodeproj -scheme Gallery -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' ARCHS=arm64 -only-testing:GalleryTests/ContactSheetRenderTests
   ```
   Without `CONTACT_SHEETS_OUT` the suite is off, so test plans skip it.
2. Lay out the sheets (needs ImageMagick 7, `magick`):
   ```bash
   tools/contact-sheets/sheets.py --rendered $TMPDIR/contact-sheets/rendered --out docs/reports/<date>-phase-0-baseline
   ```
   `--width` (a frame's width, default 260 px) and `--quality` (JPEG, default 72) keep the folder small; a report's folder stays under about 15 MB.

Which entries get a large-text sheet is worked out from the source: an entry whose code, or a ForgeUI piece in its `builtFrom`, checks `isAccessibilitySize` or swaps layouts (`AnyLayout`, `ViewThatFits`). It's a heuristic that can credit an entry with a helper's branch; declaring it on the entry, like `branchesAtRegularWidth`, is a follow-up.
