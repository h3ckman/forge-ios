# Docs

A map of the iPhone and iPad app's docs: what each folder holds and where to start. The plan for every Forge repo and the decisions (D-nn) live in [forge](https://github.com/h3ckman/forge/blob/main/docs/README.md). Licensed CC BY 4.0, like forge's docs.

## Folders

| Folder | What's in it |
|---|---|
| [`conventions/`](conventions/) | The rulebooks: [UI](conventions/ui.md) (with [structure](conventions/ui-structure.md), [presentation](conventions/ui-presentation.md), [style](conventions/ui-style.md)), [SwiftUI](conventions/swiftui.md) (with [layout](conventions/swiftui-layout.md), [navigation](conventions/swiftui-navigation.md), [style](conventions/swiftui-style.md)), [Swift](conventions/swift.md), [testing](conventions/testing.md), [docs](conventions/docs.md); each rule's examples, reasons and Apple sources in [`conventions/reference/`](conventions/reference/): [UI](conventions/reference/ui.md) ([structure](conventions/reference/ui-structure.md), [presentation](conventions/reference/ui-presentation.md), [style](conventions/reference/ui-style.md)), [SwiftUI](conventions/reference/swiftui.md) ([layout](conventions/reference/swiftui-layout.md), [navigation](conventions/reference/swiftui-navigation.md), [style](conventions/reference/swiftui-style.md)), [Swift](conventions/reference/swift.md), [testing](conventions/reference/testing.md) |
| [`app/`](app/) | The app as a whole: [overview](app/overview.md) (screens and flows, tab by tab), [navigation](app/navigation.md), [system surfaces](app/system-surfaces.md), [files and AR](app/files-and-ar.md), [size](app/size.md), [problem reports](app/problem-reports.md) |
| [`features/`](features/) | [Discover](features/discover.md), [Create](features/create.md), [the plate](features/plate.md), [AI](features/ai.md) |
| [`ui/`](ui/) | [The Gallery](ui/gallery.md), [shared components](ui/components.md), [help and tips](ui/help-and-tips.md), [snapshot tests](ui/snapshot-tests.md) |
| [`guides/`](guides/) | [TestFlight](guides/testflight.md), [printing on a real printer](guides/printing-on-a-real-printer.md) |
| [`store/`](store/README.md) | The App Store listing, privacy, age rating, review notes, screenshots, [compliance](store/compliance.md) for an AGPL app, and [Apple's rules on plug-ins, downloaded code and AI-made content](store/plug-ins-and-generated-content.md) |
| [`plans/`](plans/README.md) | Plans in progress; finished ones in `plans/done/` |
| [`reports/`](reports/) | Dated records, frozen: device tests, audits, mockup reviews, the [on-device model comparison](reports/ai/local-model-comparison.md), [Paseo's plug-ins](reports/2026-12-23-paseo-plugins.md) as App Store precedent |
| [`mockups/`](mockups/README.md) | Design rounds as plain HTML |

## Where to start

| To… | Read |
|---|---|
| Build and run the app | [`AGENTS.md`](../AGENTS.md) |
| Learn the rules | [`CONVENTIONS.md`](../CONVENTIONS.md), then [`conventions/`](conventions/) |
| Change a screen or the kit | [`conventions/ui.md`](conventions/ui.md), [`conventions/swiftui.md`](conventions/swiftui.md), [`ui/gallery.md`](ui/gallery.md) |
| Work on a feature | Its doc in [`features/`](features/), and [`app/overview.md`](app/overview.md) for the tab it lives in |
| Write or run tests | [`conventions/testing.md`](conventions/testing.md), [`ui/snapshot-tests.md`](ui/snapshot-tests.md) |
| Ship to TestFlight or the App Store | [`guides/testflight.md`](guides/testflight.md), [`store/`](store/README.md) |
| See what's in progress | [`plans/`](plans/README.md) |
| See what's next | [`roadmap.md`](roadmap.md); the cross-repo gates are in forge's roadmap |

## Doc rules

The doc rules: forge's shared ones ([`docs/conventions/docs.md`](https://github.com/h3ckman/forge/blob/main/docs/conventions/docs.md), forge DOC-n), and this repo's own in [`conventions/docs.md`](conventions/docs.md) (DOC-n): where each kind of doc goes.
