# App Store and TestFlight: AGPL-3.0 compliance

_Status: kept current; written 2026-12-10 (forge D-38, D-43, D-23, D-32). **Not legal advice.** **Decided (Alex, 2026-12-10):** the free store build ships OrcaSlicer on device now, accepting the residual risk below; our own engine, written from scratch and MPL-2.0 (D-32), becomes the store build's on-device engine once the scoreboard (D-41) says its prints are good; that removes the conflict and makes a paid store build possible. Work: [forge-ios#8](https://github.com/h3ckman/forge-ios/issues/8)._

## Why this note exists
The app is AGPL-3.0 because it links OrcaSlicer's engine (libslic3r) through SlicerKit's engine package (D-23). The plan (D-43) is a public TestFlight beta first, then a free App Store release with Orca on the device, as OrcaPad and PalmSlice do. This page says what we do to comply, what risk remains even so, and what happens if a listing is pulled.

## What we do to comply
- **Source and licences in the app:** Settings › Licenses shows, without a connection, the AGPL-3.0 text, SlicerKit's and Sampo3D's MPL-2.0, and the license text of everything the app ships or downloads. Its rows come from this repo's [`third-party.json`](../../third-party.json) and from the notices SlicerKit (OrcaSlicer and its libraries) and Sampo3D (its Rust libraries and fonts) carry ([forge-ios#436](https://github.com/h3ckman/forge-ios/issues/436)).
- **Notices kept intact:** every source file starts with its SPDX line; third-party code stays under `third_party/` with its licence; copyright and licence notices of everything we ship stay in the binary's Licenses screen.
- **Corresponding source for every build:** each TestFlight and App Store build is made from a tagged commit in this repo, and Settings › Source Code opens that tag (`FORGE_SOURCE_TAG`, set only by `apple.yml`'s TestFlight job; any other build says Development build and opens the repo). The tag pins one SlicerKit release, which pins one OrcaCore release with its build recipe, so the full corresponding source of the engine is reachable from the same link. Nothing in a shipped build comes from code that isn't public.
- **AGPL §13 (network use):** the app offers no network service to others; the optional hub (forge `services/hub`) is a separate program with its own source.
- **Signing keys:** AGPL §6's "Installation Information" applies to conveying a *User Product*; an app download doesn't transfer a device, so the risk here is low. We don't publish Apple signing keys (Apple's PLA §5.1 says open-source licences can't require that).
- **Own the app's code (CLA):** outside contributions to this repo come in under a contributor licence agreement ([`../CONTRIBUTING.md`](../../CONTRIBUTING.md)), so the copyright in Forge's own code stays with the project. The MPL-2.0 packages and SlicerKit keep the DCO (D-23).

## The residual risk, plainly
We can do everything the AGPL asks. The conflict is in Apple's terms, which bind every App Store and TestFlight user:
- **Apple's Standard EULA (a)** grants a "nontransferable license" and says users may not transfer, redistribute or sublicense the app. Its open-source carve-out covers only the sentence on copying, modifying and reverse engineering, not redistribution.
- **A custom EULA can't fix it:** the Program License Agreement (Schedule 1 §3.2, Exhibit B ¶1–2) requires the non-transferable grant bound by the Usage Rules, and the Apple Media Services Terms §F (Usage Rules) apply regardless.
- **These collide with AGPL-3.0 §10 ¶3** (no further restrictions on the rights the licence grants) **and §12** (if you can't satisfy both, don't convey).
- **It binds only licensees.** A copyright holder isn't bound by their own licence (GPL FAQ, "DeveloperViolate"), so Forge's own code, held under the CLA, is no problem. Signal ships AGPL code on the App Store on this model. **libslic3r is where Forge is a licensee:** it has hundreds of copyright holders (Slic3r, Prusa Research, Bambu Lab, Orca contributors) and no CLA, so their permission can't be collected.
- **Apple's own levers:** the PLA requires developers to comply with open-source licences (§3.3.4(A)(v)) and lets Apple stop distribution on an infringement claim (Schedule 1 §6.3).
- **Channels:** the iOS App Store **and TestFlight** both carry the conflict for third-party AGPL code, so the public beta has the same exposure as the store. A Mac build distributed with Developer ID and notarization has no conflict (no Standard EULA or Usage Rules). EU alternative marketplaces: not verified.
- **Enforcement record:** GNU Go (the FSF, 2010) and VLC (one contributor, 2011). Both were complaints that led Apple to remove the app, not lawsuits, and we found no later case.

So the realistic worst case is **removal of the listing after one copyright holder complains**, not a lawsuit. Other AGPL and GPL apps are in the store today, but the risk is real and outside our control.

Source for the points above: a third-party risk assessment of the current Apple texts (retrieved 2026-09-16), [agpl-apple-pla.md](https://github.com/IIxauII/coachemon/blob/research/agpl-apple-pla/docs/research/agpl-apple-pla.md). Not legal advice, theirs or ours.

## If a listing is pulled
1. **The source stays public** and every tagged build can still be built and installed by anyone with Xcode and an Apple developer account; nothing about the project's openness changes.
2. **A build without AGPL code on the device:** on-device slicing through our own engine (MPL-2.0, D-32; decided, and the planned store engine anyway) when it's ready, or slicing on the user's Pi through forge-hub (D-05). The engine sits behind SlicerKit's ABI and the app's `any SlicingEngine` seam, so the swap is a build change, not a rewrite. Everything else (Printer tab, projects, Discover, scanning) contains no AGPL code and keeps working.
3. **Tell users plainly** (landing page, GitHub Releases) what happened, how to keep using the open build, and when the replacement ships.
4. **Respect the complaint:** don't re-submit the same build; talk to the person who complained if they're open to it (Alex handles contact, D-43).

## Before the first store submission (checklist)
- [x] Alex confirms the store route (D-38): Orca now, our own engine next (2026-12-10).
- [x] Settings › Licenses: AGPL and MPL texts, a text for everything shipped, and Settings › Source Code opening the build's tag ([forge-ios#436](https://github.com/h3ckman/forge-ios/issues/436)).
- [ ] The build's tag is pushed and its SlicerKit and OrcaCore releases are public.
- [ ] Privacy policy ("collects nothing") and App Store privacy labels (D-43): drafted in [`store/`](README.md) ([#93](https://github.com/h3ckman/forge-ios/issues/93)), Alex approves and publishes.
- [ ] The fallback route above has an owner and a rough date.
- [ ] Anything the app runs or lets people make beyond its binary (SCAD scripts, AI-written generators, shared generators, plug-ins) checked against [`plug-ins-and-generated-content.md`](plug-ins-and-generated-content.md), and described in the App Review notes.
