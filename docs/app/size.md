# App size

**Status:** measured on every pull request; within budget, 2026-12-11 ([h3ckman/forge-ios#53](https://github.com/h3ckman/forge-ios/issues/53)).

Forge links OrcaSlicer's engine (through SlicerKit), llama.cpp, RealityKit and app extensions, with ViewportKit and a wgpu G-code renderer coming. People download it over cellular, at a printer, in a garage. This page says how big it is, how that's measured, the budget, and what keeps it small.

## The budget
| | Worst-case download | Why |
|---|---:|---|
| **Limit** | 200 MB | Apple's over-the-air limit: past it, iOS asks before downloading over cellular (by default; people can change it in Settings › App Store). The job **fails**. |
| **Budget** | 100 MB | Half the limit. Room for ViewportKit, the wgpu renderer, app icons and artwork, and the estimate being off, while staying far from the prompt. The job **warns**. |
| **Growth** | +5 MB in one change | A change that adds this much gets a warning, so it's a decision, not an accident. |

The budget is checked on the *worst case* (below), the number least likely to be beaten by App Store Connect's own. Change the numbers in [`tools/app-size/config.json`](../../tools/app-size/config.json), and the reasons here.

## Where it stands
Release archive of `main` plus this page's trims, 2026-12-11 (SlicerKit 0.0.2 with engine-orca-2.5.3-r2, llama.cpp b13146):

| | Download | Download, worst case | Install |
|---|---:|---:|---:|
| Before the trims | 21.5 MB | 40.0 MB | 57.6 MB |
| **Now** (every variant) | **20.6 MB** | **39.1 MB** | **51.0 MB** |

| Component (now) | Download | Worst case | Install |
|---|---:|---:|---:|
| SlicerKit: Orca engine (`OrcaEngineCore.framework`, 13 MB of it printer profiles) | 11.2 MB | 20.3 MB | 24.9 MB |
| llama.cpp (`llama.framework`, Metal library embedded) | 4.3 MB | 7.9 MB | 13.8 MB |
| Extensions (widgets and the Live Activity, Quick Look preview and thumbnails, share) | 2.0 MB | 4.3 MB | 4.9 MB |
| Forge packages (in the main binary) | 1.4 MB | 2.9 MB | 3.2 MB |
| App code | 1.1 MB | 2.4 MB | 2.7 MB |
| SlicerKit's Swift (GCodeKit, GCodeKitUI, Viewport, engine glue) | 0.4 MB | 0.9 MB | 1.0 MB |
| Assets, resources, the rest | 0.2 MB | 0.2 MB | 0.4 MB |

RealityKit, ARKit and the other system frameworks cost nothing: they're part of iOS. The variants come out the same because the app has no asset catalogs yet; they'll differ once icons and artwork arrive. ViewportKit and the wgpu renderer get their own rows when they land. Each pull request's comment has the current numbers.

## How it's measured
The **App size** workflow ([`.github/workflows/app-size.yml`](../../.github/workflows/app-size.yml)) runs nightly on `main`, on demand, and on a pull request with the **`size`** label (macOS runners are scarce, so pull requests don't run it by default):
1. Archives Forge, Release, for `generic/platform=iOS`, unsigned, with a linker map (`LD_GENERATE_MAP_FILE=YES`).
2. [`tools/app-size/size_report.py`](../../tools/app-size/size_report.py) does what App Thinning does, because Apple's own thinning report (`xcodebuild -exportArchive`) needs a signing team that CI doesn't have:
   - **Architectures:** iOS devices are arm64 only, so nothing to cut. Any other slice is an error: a fat binary, an iOS Simulator or Mac slice, or debug info (`__DWARF`, a dSYM) in the bundle fails the job. So does model weights (`.gguf`, `.safetensors`): Forge's on-device model is a Background Assets download, never in the bundle ([`ai.md`](../features/ai.md)).
   - **Assets:** every compiled asset catalog (`.car`) is thinned per variant with `assetutil` (idiom, scale, display gamut, GPU class, memory), as the App Store does. Variants: the iPhone 18 Pro, the iPhone SE (2nd generation, the smallest iPhone iOS 27 runs on), an iPad at 2×.
   - **Three sizes per variant:** *install* (the thinned bundle's bytes); *download* (the bundle zipped, which is what Apple's thinning report calls "compressed"); *download, worst case* (the same with every executable's `__TEXT` uncompressed, because the App Store encrypts code with FairPlay and encrypted bytes don't compress). App Store Connect's figure is the last word; this is the upper bound to check against.
   - **By component:** files by path (the Orca engine, llama.cpp, extensions, assets and resources, wgpu and ViewportKit when they arrive), and the main binary split by package with the linker map (the Swift packages, SlicerKit's Swift code included, link into it statically).
3. Compares with the last report from `main` (the latest nightly or on-demand run, kept 90 days as the `app-size-report` artifact) and posts the table as the job summary and one pull request comment, updated on every push.

Locally, after an archive (in Claude Code, run each command as it's written here, with no `cd` before it or redirect after it, so it runs outside the sandbox):
```sh
xcodebuild archive -project Forge.xcodeproj -scheme Forge -configuration Release -destination 'generic/platform=iOS' -archivePath build/Forge.xcarchive -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO LD_GENERATE_MAP_FILE=YES
python3 tools/app-size/size_report.py --app build/Forge.xcarchive/Products/Applications/Forge.app --link-map "$(find build/dd -name 'Forge-LinkMap-*-arm64.txt' -path '*Forge.build*' | head -1)"
```

## What keeps it small
- **Release settings** (`Config/Base.xcconfig`): dead-code stripping, stripped installed products and Swift symbols, asset catalogs compiled for size.
- **Prebuilt frameworks stripped:** Xcode strips what it links but never a prebuilt framework, and the Orca engine arrives with about 49,000 local symbols. The Forge target's last phase ([`tools/app-size/strip-frameworks.sh`](../../tools/app-size/strip-frameworks.sh)) runs `strip -x` on each embedded framework when archiving, then signs it again. Exported symbols stay, so crash reports still symbolicate; llama.cpp's dSYM is in the archive.
- **Device slices only:** Xcode copies just the `ios-arm64` slice of each XCFramework; the report fails if that ever changes. Headers and module maps are left out of embedded frameworks.
- **No model in the binary:** the 1.3 GB model is a Background Assets download, on first use ([`ai.md`](../features/ai.md)).
- **Rust** (SlicerKit's native engine now; ViewportKit and the wgpu renderer later): release profiles with LTO, one codegen unit and `strip = "symbols"`; `opt-level = "s"` where the benchmarks allow it. Those settings live in those repos; the report shows the result here.

## Next
- Strip the Orca engine in SlicerKit's release (keeping its dSYM), and look at its 13 MB of bundled printer profiles (vendor subsets or on demand): the biggest install-size win left.
- A signed export in CI once there's a team for TestFlight (D-43), to put Apple's own App Thinning report beside this one.
- Try `-Osize` for the app's Swift code against MeshKit's and the Workspace's timings.
