# The iPad mini's tabs, before and after

_2026-12-24 ([h3ckman/forge-ios#164](https://github.com/h3ckman/forge-ios/issues/164)). Frozen report: not updated after it merges. How the tabs work now is in the kept-current [`docs/app/navigation.md`](../app/navigation.md)._

Taken by `App/UITests/TabBarUITests.swift` in demo mode on an iPad mini (A17 Pro) simulator, iOS 27.2, Xcode 27.2 (27B52).

## Portrait
Before, *Printer* was behind the arrow at the bar's end, and opening Library slid the sidebar over the projects. Now every tab is in the bar, with Discover's tab reading *Browse*, and Library keeps the bar.

| | Before | After |
|---|---|---|
| Discover | ![Before: Discover in portrait, Printer behind the arrow](2026-12-24-ipad-mini-tabs/before-portrait-discover.jpg) | ![After: Discover in portrait, every tab in the bar](2026-12-24-ipad-mini-tabs/after-portrait-discover.jpg) |
| Library | ![Before: Library in portrait, under the sidebar](2026-12-24-ipad-mini-tabs/before-portrait-library.jpg) | ![After: Library in portrait, under the bar](2026-12-24-ipad-mini-tabs/after-portrait-library.jpg) |

## Landscape
Unchanged: the bar with its full names, and the sidebar beside Library.

| | Before | After |
|---|---|---|
| Discover | ![Before: Discover in landscape](2026-12-24-ipad-mini-tabs/before-landscape-discover.jpg) | ![After: Discover in landscape](2026-12-24-ipad-mini-tabs/after-landscape-discover.jpg) |
| Library | ![Before: Library in landscape, beside the sidebar](2026-12-24-ipad-mini-tabs/before-landscape-library.jpg) | ![After: Library in landscape, beside the sidebar](2026-12-24-ipad-mini-tabs/after-landscape-library.jpg) |
