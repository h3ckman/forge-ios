# Brand colour tokens: before and after (2026-12-12)

**Frozen report.** The check that adding `Tokens.Color.accentText` and `Tokens.Brand` ([h3ckman/forge-ios#88](https://github.com/h3ckman/forge-ios/issues/88)) changed nothing on screen except the one place meant to change.

## How
`main` (1740ce0) and the branch were built for the simulator and installed in turn on one iPhone 18 Pro simulator, status bar fixed at 9:41. Screens: the welcome on first launch, and Discover with the welcome skipped. Modes: light, dark, light and dark with Increase Contrast. Pixels were compared channel by channel (a difference above 8 of 255 counts). Projects, Printer, Create, Search and the other welcome pages are covered by the app's 79 snapshot references (light and dark, every layout class), which all pass on the branch.

## Result
| Screen | Light | Dark | Light, Increase Contrast | Dark, Increase Contrast |
|---|---|---|---|---|
| Welcome | badge label only (7,605 pixels) | identical | identical | identical |
| Discover | identical | identical | identical (the status bar's Dynamic Island aside) | identical |

The one change: the welcome's "Runs on your device" badge moves from the accent `#E0531B` (3.9:1 on white) to `accentText` `#C2410C` (5.2:1). Before on the left, after on the right:

![The welcome badge in light mode, before and after](2026-12-12-brand-tokens/welcome-badge-light.png)

`HoldToConfirmButton`'s bar label also uses `accentText` now, but the app's only hold-to-confirm button is the destructive emergency-stop ring, so nothing on screen shows it.
