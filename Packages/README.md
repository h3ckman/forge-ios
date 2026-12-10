# Packages

The app's Swift packages (D-35). They all start here; a package moves out (to `forge`, or its own repo) when a second app needs it, with its history. Built so far: `PrinterKit` ([forge-ios#3](https://github.com/h3ckman/forge-ios/issues/3)) and `ForgeUI`'s layout helper; the others are placeholders holding only their license.

| Package | Kind | License | What it is |
|---|---|---|---|
| `ForgeCore` | Portable | MPL-2.0 | Domain models, units, errors, flows (slicing and preflight state machines) |
| `PrinterKit` | Portable | MPL-2.0 | `PrinterHost` and the Moonraker client (JSON-RPC over WebSocket, merged live state, reconnect, uploads with checksum, print control), plus `pk-probe`, a read-only command-line check against a real printer. iOS 17 / macOS 14 and later. Its own public library once its API settles (D-35) |
| `ProjectFormat` | Portable | MPL-2.0 | Project folders, `forge.json`, `slice.json`, G-code header parsing |
| `ForgeTokens` | Portable | MPL-2.0 | Design-token values generated from `design/tokens/` |
| `CaptureKit` | Apple-only | MPL-2.0 | Object Capture flows, turntable capture, USDZ → STL, scale tools |
| `ForgeUI` | Apple-only | AGPL-3.0 (the repo's) | Layout helper, SwiftUI tokens, shared controls |
| `ProjectStore` | Apple-only | AGPL-3.0 | Finding, coordinating, and indexing project folders |
| `ModelViewer` | Apple-only | AGPL-3.0 | Plate editor and G-code canvases |
| `DesignKit` | Apple-only | AGPL-3.0 | Templates, geometry kernel (Manifold, Apache-2.0), on-device model prompts |
| `HubClient` | Apple-only | AGPL-3.0 | Generated from the hub's OpenAPI |
| `LiveActivityShared` | Apple-only | AGPL-3.0 | `ActivityAttributes` shared with the widget extension |

**Portable** = Foundation and Swift concurrency only (no SwiftUI, UIKit, Combine, SwiftData), built and tested on Linux in CI, so Android can reuse it later (D-29).

**MPL-2.0 packages** have their own `LICENSE` and must stay free of AGPL-derived code: written from scratch, never copied from OrcaSlicer, PrusaSlicer, or other AGPL sources (D-23). Each source file starts with `// SPDX-License-Identifier: MPL-2.0`. Packages without their own `LICENSE` are covered by the repo's AGPL-3.0.
