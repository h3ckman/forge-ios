# App size

**Status:** measured weekly on `main` and on demand; **past the budget** in the worst case since PrusaSlicer's engine (103.3 MB, a warning) ([h3ckman/forge-ios#498](https://github.com/h3ckman/forge-ios/issues/498), [h3ckman/forge-ios#395](https://github.com/h3ckman/forge-ios/issues/395), [h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415)) · **Updated:** 2026-12-29

Thingforge links OrcaSlicer's and PrusaSlicer's engines (through SlicerKit), llama.cpp, Sampo3D's wgpu renderer and geometry core (the plate, View in 3D, Quick Look, thumbnails, the generators, and SlicerKit's G-code preview), RealityKit for Object Capture, and app extensions. People download it over cellular, at a printer, in a garage. This page says how big it is, how that's measured, the budget, and what keeps it small.

## The budget
| | Worst-case download | Why |
|---|---:|---|
| **Limit** | 200 MB | Apple's over-the-air limit: past it, iOS asks before downloading over cellular (by default; people can change it in Settings › App Store). The job **fails**. |
| **Budget** | 100 MB | Half the limit. Room for app icons and artwork, and the estimate being off, while staying far from the prompt. The job **warns**. |
| **Growth** | +5 MB in one change | A change that adds this much gets a warning, so it's a decision, not an accident. |

The budget is checked on the *worst case* (below), the number least likely to be beaten by App Store Connect's own. Change the numbers in [`tools/app-size/config.json`](../../tools/app-size/config.json), and the reasons here.

## Where it stands
Release archive, 2026-12-29, Xcode 27.2, with SlicerKit 0.8.0 and both slicers' engines ([h3ckman/forge-ios#498](https://github.com/h3ckman/forge-ios/issues/498)):

| | Download | Download, worst case | Install |
|---|---:|---:|---:|
| **iPhone 18 Pro** (the other variants within 0.1 MB) | **52.8 MB** | **103.3 MB** | **122.2 MB** |
| of it, PrusaSlicer's engine (`PrusaEngineCore.framework`) | 8.3 MB | 19.9 MB | 23.2 MB |
| of it, OrcaSlicer's engine | 11.3 MB | 20.5 MB | 25.0 MB |

The worst case is 3.3 MB past the 100 MB budget and well under Apple's 200 MB limit, so the size job warns and doesn't fail. Without PrusaSlicer's engine it would be about 83 MB.

The measurement before, 2026-12-22, at `3ee1fd1c` (`main` with the scan and the plates in progress on Sampo3D, MeshKit gone): **45.8 MB** download, **86.5 MB** worst case, **101.6 MB** install. It was taken for forge's UI overhaul plan, `docs/plans/done/ui-overhaul/phase-3.md` step 2d ([h3ckman/forge-ios#377](https://github.com/h3ckman/forge-ios/issues/377)), which also checked that the app and both Quick Look extensions each link one Rust standard library. That run gave totals, not components; the last breakdown by component is the one below.

Release archive, 2026-12-21, Xcode 27.2: Sampo3D 0.6.0, SlicerKit 0.4.0 (OrcaSlicer 2.5.4), llama.cpp b13146 ([h3ckman/forge-ios#395](https://github.com/h3ckman/forge-ios/issues/395)). "Before" is the same archive of `main` at 0f296df4, on Sampo3D 0.4.0 and SlicerKit 0.3.0.

| | Download | Download, worst case | Install |
|---|---:|---:|---:|
| Before (2026-12-21) | 45.3 MB | 85.5 MB | 100.6 MB |
| **Now** (iPhone 18 Pro; the other variants within 0.1 MB) | **45.9 MB** | **86.6 MB** | **101.8 MB** |

| Component (now) | Download | Worst case | Install |
|---|---:|---:|---:|
| Extensions (widgets and the Live Activity, Quick Look preview and thumbnails, share) | 12.9 MB | 25.6 MB | 28.1 MB |
| SlicerKit: Orca engine (`OrcaEngineCore.framework`, 13 MB of it printer profiles) | 11.3 MB | 20.4 MB | 25.0 MB |
| App code | 5.0 MB | 10.9 MB | 11.6 MB |
| The rest of the main binary: Swift runtime glue, stubs, Sampo3D's Rust renderer and readers | 4.6 MB | 9.9 MB | 10.5 MB |
| llama.cpp (`llama.framework`, Metal library embedded) | 4.3 MB | 7.9 MB | 13.8 MB |
| The repo's own packages (in the main binary) | 2.7 MB | 5.7 MB | 6.1 MB |
| Assets and resources | 4.4 MB | 4.4 MB | 4.7 MB |
| SlicerKit's Swift (GCodeKit, GCodeKitUI, engine glue) | 0.4 MB | 0.9 MB | 1.0 MB |
| Sampo3D's Swift | 0.3 MB | 0.7 MB | 0.7 MB |
| ForgeLocalModel (llama.cpp glue) | 0.1 MB | 0.1 MB | 0.1 MB |

Moving to Sampo3D 0.6.0 and reading models with its readers added 0.6 MB of download and 1.1 MB worst case: 0.3 MB and 0.5 MB in the extensions, the rest in the main binary's Rust and Sampo3D's Swift.

RealityKit, ARKit and the other system frameworks cost nothing: they're part of iOS. Sampo3D's renderer is a static library, so each binary that draws links its own copy: the main app, and the Quick Look preview and thumbnail extensions. The report can't name its Rust objects as a package, so in the main binary they count under the rest of the binary. ModelViewer depends on Sampo3D's `Sampo3D` module (the camera, input and viewport) and, for still pictures, `Sampo3DFormats` (`ViewportSnapshot`, which brings the readers' Swift and their Rust bindings) since [h3ckman/forge-ios#395](https://github.com/h3ckman/forge-ios/issues/395), so both are linked into every binary that links ModelViewer: the main app and both Quick Look extensions. The preview extension links `ModelViewerWGPU` too, for View in 3D's model view. Together they cost the extensions about 0.7 MB of download and 1.3 MB worst case ([h3ckman/forge-ios#220](https://github.com/h3ckman/forge-ios/issues/220): 12.1 → 12.6 MB download, 24.1 → 25.1 MB worst case). The weekly run's job summary has the current numbers.

## How it's measured
The **App size** job, `size` in [`.github/workflows/apple.yml`](../../.github/workflows/apple.yml), runs on `main` in the weekly run (Mondays, [`weekly.yml`](../../.github/workflows/weekly.yml)) and on demand, on any branch: `gh workflow run apple.yml --repo h3ckman/forge-ios --ref <branch> -f size=true` (add `-f plan=none` to skip the tests). Pull requests don't run it: Mac runners are scarce (forge D-70):
1. Archives the `Forge` scheme, Release, for `generic/platform=iOS`, unsigned, with a linker map (`LD_GENERATE_MAP_FILE=YES`).
2. [`tools/app-size/size_report.py`](../../tools/app-size/size_report.py) does what App Thinning does, because Apple's own thinning report (`xcodebuild -exportArchive`) needs a signing team that CI doesn't have:
   - **Architectures:** iOS devices are arm64 only, so nothing to cut. Any other slice is an error: a fat binary, an iOS Simulator or Mac slice, or debug info (`__DWARF`, a dSYM) in the bundle fails the job. So do model weights (`.gguf`, `.safetensors`): Thingforge's on-device model is a Background Assets download, never in the bundle ([`ai.md`](../features/ai.md)).
   - **Assets:** every compiled asset catalog (`.car`) is thinned per variant with `assetutil` (idiom, scale, display gamut, GPU class, memory), as the App Store does. Variants: the iPhone 18 Pro, the iPhone SE (2nd generation, the smallest iPhone iOS 27 runs on), an iPad at 2×.
   - **Three sizes per variant:** *install* (the thinned bundle's bytes); *download* (the bundle zipped, which is what Apple's thinning report calls "compressed"); *download, worst case* (the same with every executable's `__TEXT` uncompressed, because the App Store encrypts code with FairPlay and encrypted bytes don't compress). App Store Connect's figure is the last word; this is the upper bound to check against.
   - **By component:** files by path (the slicers' engines, llama.cpp, extensions, assets and resources, Sampo3D's frameworks), and the main binary split by package with the linker map (the Swift packages, SlicerKit's Swift code included, link into it statically).
3. Away from `main`, compares with the newest report from `main`: the newest `app-size-report` artifact from a run on `main`, whichever workflow made it (kept 90 days; forge's metrics read the same). Posts the table as the job summary and, when the branch has an open pull request, as one comment there, updated on each run.

Locally, after an archive (in Claude Code, run each command as it's written here, with no `cd` before it or redirect after it, so it runs outside the sandbox):
```sh
xcodebuild archive -project Forge.xcodeproj -scheme Forge -configuration Release -destination 'generic/platform=iOS' -archivePath build/Forge.xcarchive -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES
python3 tools/app-size/size_report.py --app build/Forge.xcarchive/Products/Applications/Forge.app --link-map "$(find build/dd -name 'Forge-LinkMap-*-arm64.txt' -path '*Forge.build*' | head -1)"
```

Or, as one plain command for the second step, [`scripts/app-size-measure.sh`](../../scripts/app-size-measure.sh) `build/Forge.xcarchive build/dd`: the same report, plus where each binary's wgpu renderer code (`vkr_*`) comes from, read from the link maps, since the main binary is stripped.

## What keeps it small
- **Release settings** (`Config/Base.xcconfig`): dead-code stripping, stripped installed products and Swift symbols, asset catalogs compiled for size.
- **Prebuilt frameworks stripped:** Xcode strips what it links but never a prebuilt framework, and the Orca engine arrives with about 49,000 local symbols. The `Forge` target's last phase ([`tools/app-size/strip-frameworks.sh`](../../tools/app-size/strip-frameworks.sh)) runs `strip -x` on each embedded framework when archiving, then signs it again. Exported symbols stay, so crash reports still symbolicate; llama.cpp's dSYM is in the archive.
- **Device slices only:** Xcode copies just the `ios-arm64` slice of each XCFramework; the report fails if that ever changes. Headers and module maps are left out of embedded frameworks.
- **No model in the binary:** the 1.3 GB model is a Background Assets download, on first use ([`ai.md`](../features/ai.md)).
- **Rust** (SlicerKit's native engine, Sampo3D's renderer and geometry): release profiles with LTO, one codegen unit and `strip = "symbols"`; `opt-level = "s"` where the benchmarks allow it. Those settings live in those repos; the report shows the result here.

## Next
- Get back under the budget: the two engines are 40 MB of the worst case.
- Strip the Orca engine in SlicerKit's release (keeping its dSYM), and look at its 13 MB of bundled printer profiles (vendor subsets or on demand): the biggest install-size win left.
- A signed export in CI once there's a team for TestFlight (D-43), to put Apple's own App Thinning report beside this one.
- Try `-Osize` for the app's Swift code against the scan's and the plate's timings.
