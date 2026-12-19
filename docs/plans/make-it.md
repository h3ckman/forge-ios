# Plan: Make It, a part that fits ([h3ckman/forge-ios#375](https://github.com/h3ckman/forge-ios/issues/375))

**Status:** Proposal, for Alex (2026-12-18) · **Updated:** 2026-12-18

**This proposal would change decisions:** D-09 and D-45 (wording only), D-51 (a measurement binding in both AI formats) and D-61 (two manifest annotations, a probe output, one more generator, and the order of the first wave). Each change is listed under [What it changes](#what-it-changes); they go to Alex through the director.

**The question:** how Thingforge turns what a person describes, measures and photographs on a phone into a printable model that's as close as possible to the real object, or to the fit they need. Today that's Create's *Make It*, which "never really worked very well" (Alex, 2026-12-18).

**Constraints:** private and on the device by default (D-24); every piece works alone, with no printer and no account (D-36); no GPL code in a store build (D-38); "a model proposes, the app checks", with AI values always marked (D-51); fused dimensions with source and tolerance (D-45); generators are compiled Rust functions with JSON Schema settings in one core, and `csg-program` format 2 is the AI's free-form format, evaluated by the same core at G7 (D-61 option A, decided 2026-12-18; forge `docs/plans/generators.md`). Alex's rulings of 2026-12-18: don't rebuild today's basic shapes; the first new generators are Text, then a fit test, a box, a Gridfinity bin and mini bases; Make It and PartMaker are on hold for this proposal.

Claims are marked **[v]** (verified, with the source in [Sources](#sources)) or **[j]** (my judgment).

## 1. The intent
A person who needs a part (a replacement clip, a holder for this thing, a spacer for this gap, a copy of this shape) should get one that fits on the first or second print, from the phone, without learning CAD. Fit is decided by two to four dimensions (a hole, a gap, an inside size), not by the overall look, so those few numbers must come from a measurement the app can stand behind and must reach the printed part with this printer's clearance applied. Everything else (walls, fillets, the shape around the fit) can be defaults or AI's guesses, marked as such.

**"As close as possible", measured** (targets, [j]; slice 1 measures them):

| Measure | How we measure it | Target |
|---|---|---|
| Dimensional error on fit-critical features | The printed coupon or part, by calipers, typed back against the intended size | ≤ 0.2 mm with the printer's fit test done, ≤ 0.5 mm without |
| Fit | The person's answer after printing: fits, too tight, too loose | First print fits for ≥ 80 % of catalog jobs; second print for ≥ 95 % |
| Time to the first print starting | From opening Create to *Print* (or the coupon's print) | ≤ 3 min for a catalog part with calipers at hand |
| Steps | Inputs beyond the numbers themselves | ≤ 5 (choose or confirm the part, type 2–4 numbers, print) |
| Copies (Scan) | Overall size against calipers after scaling; shape against the object by eye | ±0.5 mm on the scaled axis |

## 2. Why today's Make It doesn't work
- **Four shapes, lofted by hand** (`App/Sources/Create/PartMaker.swift:11-12`, `:157-195`): no hole through a side, no curve, so most replacement parts can't be made at all.
- **AI and building don't meet:** *Suggest values* chooses among seven templates and adds values to the capture, but nothing builds from them ("Building the part from a template comes with on-device design", `TemplateSuggestion.swift:209`); three of the seven have no shape in PartMaker.
- **The shape is chosen by keywords** (`PartMaker.swift:70-79`), and the camera's *Use* stands in for inside sizes by subtracting walls (`:137-143`), so a LiDAR box ±9 mm becomes a "fit".
- **No clearance per printer and no feedback:** a fixed 0.3 mm lid clearance (`:111`), no way to say "too tight" and get a better second print.
- **LiDAR can't measure what decides fit:** the app's own rule makes anything under about 25 mm "too uncertain to use" ([`features/create.md`](../features/create.md), *Measuring*), and published tests agree (§3.5).

## 3. The iOS constraints found

### 3.1 Running a program the AI wrote
- **App Review Guideline 2.5.2** [v]: apps "may not … download, install, or execute code which introduces or changes features or functionality of the app". (Guidelines last updated October 16, 2026.)
- **Developer Program License Agreement §3.3.1(B), Executable Code** [v]: "an Application may not download or install executable code. Interpreted code may be downloaded to an Application but only so long as such code: (a) does not change the primary purpose of the Application … (b) does not bypass signing, sandbox, or other security features of the OS; and (c) … does not create a store or storefront for other Applications." (Numbered 3.3.2 in older versions.)
- **Guideline 4.7** [v] covers software "not embedded in the binary" (HTML5 mini apps, games, chatbots, plug-ins, emulators) with moderation, an index and age gating. It doesn't describe a part file.
- **Guideline 5.1.2(i)** [v]: "clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so."

**What this allows and forbids** [j]:
- **Allowed:** a generator filled with values (plain data, compiled code). A `csg-program` evaluated by our compiled core is a document, like an SVG or a 3MF: it has no loops, functions, conditionals, I/O or calls into the OS; its expressions are arithmetic only (`CSGProgram.swift:379-449`), and it can't add a feature the app doesn't have. It isn't executable code, and even read as interpreted code it meets all three conditions of §3.3.1(B). Whether it's written by the model on the device or returned by the person's cloud provider makes no difference to that.
- **Riskier, and not needed:** shipping a general interpreter (Lua, JavaScript, Python) for model-written scripts. JavaScriptCore and other interpreters are allowed and apps that run user scripts are on the Store, but every capability the script language has is one more thing to argue in review and to secure.
- **Forbidden:** OpenSCAD in the store build (GPL, D-38), and any download that unlocks features (§3.3.1(C)).
- **Disclosure:** photos or descriptions sent to Claude or OpenAI need the explicit, per-provider permission the app already asks for (ai.md, *Providers*); sending photos will need it to say so.

### 3.2 No JIT
- **Just-in-time compilation is offered to third parties only through BrowserEngineKit,** for alternative browser engines in the EU and Japan, under entitlements requested from Apple [v]. I found no other JIT entitlement for iOS apps [j: absence, not a statement by Apple].
- **What it rules out:** a WASM runtime with a JIT (Wasmtime, V8) running the web build of the core inside the app; LLVM-style compilation of generated code.
- **What stays fine:** the core compiled ahead of time into the app (the XCFramework, D-61), interpreters, and data formats evaluated by compiled code. Nothing in options A–C needs a JIT.

### 3.3 The on-device models
- **Apple's Foundation Models: 4,096 tokens per session** [v, TN3193], shared by instructions, prompts, tool definitions and their output, the guided-generation schema and the answer; `contextSize` gives the figure at runtime (iOS 26.4 on) [v]. It does guided generation and tool calling [v]. Whether iOS 27's model version changed the figure isn't documented [gap]; read `contextSize`.
- **What fits:** `create.fill-generator` asks for 3,000 tokens [v, forge `ai/create.fill-generator.json`], so picking among a short list and filling one generator fits; a long catalog's summaries or a large manifest won't, and needs a two-session step (choose, then fill). `create.csg-program` needs 32k and is never offered on the device (ai.md) [v].
- **Thingforge's model** (Qwen3.5 2B, llama.cpp, GBNF grammar): about 440 MB above the app's footprint, no increased-memory entitlement needed, refused under 3.5 GB of RAM (ai.md) [v]. Its context is ours to set, but a 2B model writing CSG topology is not credible [j]; Text-to-CadQuery's fine-tuned 0.5B–7B models reach volumetric IoU 0.74 at best on held-out parts [v], which is a shape score, not a fit.
- **Memory:** the increased-memory-limit entitlement "is only available on some device models"; apps must still work without it and check `os_proc_available_memory` [v]. It matters only if the core and a model run at once on large meshes (Scan).
- **Heat and battery:** a fill is one short call; a build under 100 ms (simple) to 2 s (lithophane) is the core's target (generators plan) [v]. The camera already sheds work when the phone is warm (create.md, *Pressure*). Neither shapes the choice [j].
- **Apple's Private Cloud Compute model** (iOS 27, `PrivateCloudComputeLanguageModel`) offers "a larger context window and stronger reasoning" [v, Apple's docs], with no API key. Its size, quotas and terms for this use I couldn't confirm [gap]. It's still cloud under D-24.

### 3.4 What leaves the device
Options A and C work entirely on the device. Option B's program writing needs a large model, which today means the person's own Claude or OpenAI key (Lead), or later PCC; evaluation and checking stay on the device.

### 3.5 Accuracy of the phone's sensors
- **LiDAR:** ±1 cm absolute for objects over 10 cm (iPhone 12 Pro) [v, Luetzenburg 2021]; RMSE about 2 cm on objects 0.8–42.5 cm, with no gain from 12 Pro to 15 Pro [v, Erland & Gaulton 2026]. Frame-to-frame repeatability is 0.2–0.4 mm [v, Zenodo], but that's precision, not accuracy. **Consequence:** LiDAR sizes the overall envelope of something big (a holder for a 160 mm object); it never sets a hole, peg or gap. Our ±(5 mm + 1 %) rule is in line.
- **Object Capture:** within 0.23–0.47 mm when scaled by a reference spanning most of the object, 1.5–1.9 mm with a small reference [v, Hurst 2024, Object Capture on a Mac with DSLR photos]. No peer-reviewed figure exists for the phone's own `.reduced` reconstruction [gap]. **Consequence:** a copy is good when scaled by a caliper measurement of its longest side; small features of the copy aren't to be trusted for fit.
- **Image-to-3D (Meshy, Tripo, MakerLab):** the vendors themselves say the models don't hold measurements and must be scaled in the slicer; tests of a standard nut failed [v]. Not an option for fit.

### 3.6 Others' approaches, and what makes a part fit
- **Zoo** writes KCL into its own B-rep kernel; good on simple dimensioned parts, failed a 24-tooth gear in an independent test, single parts only [v]. **Adam/CADAM** writes OpenSCAD, shows every number as a slider and edits it without calling the model [v]. **Text-to-CadQuery, CAD-Coder** (text and image to CadQuery) improve shape scores with fine-tuning [v].
- **Why most don't fit** [j]: they take dimensions from words or a picture, not a measurement; they know nothing of the printer's clearance; and they stop at a model, with no test print and no correction. Adam's sliders are the one idea to take: once the program exists, numbers change without the model.
- **What makes a part fit** [j, from forge `research/generators.md`]: the critical sizes measured to 0.1 mm (calipers), the printer's clearance (lid clearance in the wild runs 0.12–0.30 mm; peg holes 1.95 vs 2.1 mm decide fixed vs turning) [v], and a cheap check before the full print.

## 4. The options
Each assumes the generator core (G1) exists and the person refines the result in a form. None needs a JIT, OpenSCAD or a server.

### Option A: generators, filled from measurements
**How it works:** the AI (or the person, or the description's words) picks a generator from the catalog and fills its settings; measured dimensions bind to settings by the manifest, not by the model. Covers replacement and fit jobs only as far as the catalog reaches. To reach further, one more generator: **Custom Part**, a block, plate or cylinder with a list of features (holes through any face, slots, pockets, counterbores, a lip), each positioned and sized by settings. It's still a compiled function with a JSON Schema manifest, so every provider's constrained output can fill it on the device.

**The flow on an iPhone:**
1. Describe it or point the camera at it ("a knob for this 6 mm D-shaft").
2. Make It proposes a generator (AI or words) and shows its preview with the fit-critical sizes as empty labels on the model.
3. Measure each with calipers (typed) or LiDAR where the size allows; values fill the labels with their badges.
4. Adjust in the form (the generator's settings); the preview rebuilds in under 100 ms.
5. *Print a fit check* (a coupon, §6) or *Print*.
6. After printing: fits, tight, loose; tight or loose adjusts that setting's clearance and offers the next print.

**Device and cloud:** all on the device. AI on Help (Apple or Qwen) or Lead (Claude); Off works with words and the form.

**Accuracy:** printed fit-critical error is the printer's (0.1–0.3 mm on FDM [j]) once the fit test has set its clearance; overall sizes from LiDAR ±1–2 cm.

**App Store:** no question (compiled code and values).

**Work** (S ≈ days, M ≈ a week, L ≈ several weeks, one engineer; [j]):
- Manifest annotations `x-measure` and `x-fit` (forge spec; S), and the core reporting probes (§5; M).
- Make It over generators: the generator sheet, labels on the model, Still wanted from `x-measure` (M), reusing G3's editor and AI fill, the capture's fused dimensions and `FilledTemplate`'s checks.
- Fit coupon (core op over each generator's fit-critical regions; M) and the fit answer that adjusts clearance (S).
- Custom Part generator (L), with its eval cases.
- Uses: G1 core, G3 generators in the app, G5's fit test, box and the ported hook, L bracket, cable clip and knob; `create.fill-generator`; ProjectFormat's readings.

**Risks:** the catalog misses the job (a broken clip of an odd shape); Custom Part's feature list is too large a schema for 4,096 tokens; the AI picks the wrong generator. Mitigations in §7.

### Option B: the AI writes a bounded `csg-program`
**How it works:** a large model writes a format-2 program (OpenSCAD op names, at most 200 nodes, lengths within ±1,000 mm, arithmetic expressions over named parameters [v, forge `spec/csg-program.schema.json`]); the core evaluates it (G7's `CoreKernel`), checks watertightness, bed fit and sizes, and returns findings the model fixes through `check_program` before answering. New: a parameter may **bind to a capture dimension** (`"bind": "<dimension id>"`, plus a fit kind), so the measured value and the printer's clearance replace the model's number, and the checker probes the built part to confirm the bound feature measures what was measured. Parameters show as sliders, changed without the model (Adam's idea).

**The flow on an iPhone:** as in A, but step 2 is "Design it with Claude" on Lead: the model asks its fit questions, writes the program, the preview shows bound sizes as labels; the person adjusts sliders or asks for a change in words.

**Device and cloud:** the program is written in the cloud (the person's key; later perhaps PCC); evaluation, checks, preview and printing on the device. On Help or Off, B isn't offered and A applies.

**Accuracy:** bound sizes as A; the rest of the shape as good as the model's reading of the request. Text-to-CAD research reports shape scores, not fit [v]; expect a usable first draft for simple prismatic parts and misses on complex ones (Zoo's gear) [j].

**App Store:** allowed (§3.1): a data document evaluated by compiled code; disclosure under 5.1.2(i) as today.

**Work:** G7's `CoreKernel` (planned; M–L), the `bind` field and probe check (forge spec and checker; M), the instruction set and its eight eval cases rerun on the real kernel (M), sliders over program parameters and the provenance record (M). Uses `CSGChecker` (`CSGProgram.swift:226-372`), `check_program`, the AI providers and labels.

**Risks:** cloud only, so most people never see it; quality varies by model and costs the person money; programs that pass the checker but are wrong in intent. It waits for G7, which "can slide" (generators plan).

### Option C: scan first, fitted with primitives
**How it works:** Scan's walk-around builds a mesh, MeshKit repairs, bases and scales it by one caliper measurement (all built: create.md, *Make a model*); new: fit planes, cylinders and holes to the mesh (RANSAC-style), snap their sizes to measured values, and rebuild those features exactly (or keep the mesh and boolean measured features into it with a format-2 program's `import`).

**The flow on an iPhone:** walk around (2–3 min), review and build (minutes at `.reduced`), set the base and scale, tap a fitted hole or face to give it its measured size, print.

**Device and cloud:** on the device; the Mac helper (D-19) for `.raw` detail when it exists.

**Accuracy:** overall shape within 0.5–2 mm when scaled on its longest side (§3.5); fitted features as good as the typed value; small features (under 5 mm) lost [j].

**App Store:** no question.

**Work:** feature fitting and snapping (L–XL, research-grade; MeshKit or the core at G7), a mesh-editing UI (L). Uses Object Capture, `Reconstruction`, MeshKit's recipe and `ScanReading`, all built.

**Risks:** the scan of a broken or small part is the weakest input we have; shiny, dark or thin parts scan badly; the work is the largest and least certain. Best for the copy job, where it already works without fitting.

### At a glance
| | A: generators | B: AI program | C: scan and fit |
|---|---|---|---|
| Jobs covered | Fit jobs; replacements the catalog or Custom Part reaches | Any prismatic part a model can describe | Copies; replacements whose fit features can be fitted |
| Runs | Device | Cloud writes, device builds | Device |
| Fit-critical accuracy | Calipers + printer clearance | Same, through binding | Same, through snapping |
| Waits on | G1, G3, G5 (+ Custom Part) | G7 | Research, G7 |
| Size | M–L | M–L after G7 | XL |

## 5. The interfaces
```
Capture (ProjectFormat)          Make It (app)                Core (ViewportKit, Rust)
dimensions: id, label,     ─▶  binds dimensions to      ─▶  Generator::from_values(values, cx)
  readings (value, source,       settings by x-measure;       Build::check(cx) → findings
  ± tolerance, ai)               asks for missing ones;       Build::build(cx) → parts + probes
fit answers (after print)        AI fills the rest       ◀─  coupon(parts, fit regions) → part
                                 (fill-generator or          CoreKernel.build(program) (G7)
                                  csg-program + bind)
```
- **Capture → Make It** (exists): `PartDimension` with every `DimensionReading` and the best one (D-45). New: a reading may record **what it mates with** (`hole`, `shaft`, `gap`, `inside`, `outside`), from the prompt.
- **Manifest (core → app and AI)**, new annotations in forge `spec/generator.schema.json`:
  - `x-measure: "<DimensionPrompt id>"`: this setting takes that measurement as given; the app binds it, the model never writes it.
  - `x-fit: {"kind": "hole|shaft|gap|inside|outside", "clearance": "printer.fit_clearance"}`: the core applies the printer's clearance on the right side of the number. The plan already has `x-default-from: printer.fit_clearance` (generators plan) [v]; this generalizes it.
- **AI → Make It** (exists): `create.fill-generator` returns `generatorId`, `values` and `basis` [v]; measured settings are dropped from what it may write. For B, the program's parameters may carry `bind`.
- **Make It → core** (exists in G1): values as one JSON object and a `Context` with the printer and bed; `Context`'s fields weren't readable [gap], and must carry `fit_clearance` per printer and material.
- **Core → Make It**, new: **probes**, named measurements of the built part (`{"id", "setting", "value_mm", "at": [x, y, z], "axis"}`), so the preview labels the real geometry ("5.2 mm = 5.0 measured + 0.2 clearance") and B's checker can compare bound features with what was built; and a **coupon**: the fit-critical regions cut out with a thin base (plane cuts and an intersection the core already has).
- **Make It → project** (exists, D-61): `generator.json` beside the model; new fields: the bound readings' ids and the fit answers, so a reopened part keeps its measurements and its history.
- **Boundaries:** the model never writes a measured number; the core never reads the capture; the app never computes geometry.

## 6. Recommendation and a first slice
**Recommended: A as the spine, with the fit loop, then B on Lead after G7; C stays Scan's copy path without feature fitting for now.**
- A is the only option that works for everyone on the device, today's on-device models can do its AI step, and it has no App Store question. Its weakness, catalog coverage, is cheaper to fix with one Custom Part generator than with B's cloud dependency.
- The gains that matter most for fit are the same in every option and are cheap: measurements bound by the manifest rather than by the model, the printer's clearance from the fit test, sizes shown on the model, and a coupon before the full print. These are where today's Make It fails (§2), not in the shape synthesis.
- B adds reach for people with a key, on the same bindings and checks, once G7 exists; it isn't worth pulling G7 forward for.
- C's feature fitting is the largest and least certain work, for the job (copies) that already works.

**The first slice (prints a real part):** the **Fit Test** and **Box** generators, Make It over them, and one coupon.
1. Fit Test (G5's, effort S [v]) saves `fit_clearance` for the printer and material.
2. "A box for this" in Create: Make It proposes Box; inside width, depth and height bind by `x-measure` to calipers or, for large objects, LiDAR; clearance comes from the fit test.
3. The preview labels the inside sizes as built (probes); *Print a fit check* prints the box's rim (the opening, 3 mm tall, about 10 minutes); *Print* prints the box.
4. **Accuracy is checked twice:** the person fits the object into the coupon (fits, tight, loose: recorded, and tight or loose adjusts the box's clearance); and in slice 1's test, Alex measures each printed inside size by calipers and types it back, which records the dimensional error per part for §1's table.
5. PartMaker and its four shapes go when this lands; nothing is rebuilt for parity.

**Done when** five real objects (from 20 mm to 150 mm) each get a box whose coupon fits on the first or second print, with the typed-back errors recorded in a report.

## 7. What could go wrong, and how we'd find out early
| Risk | Early check |
|---|---|
| The catalog misses most real jobs | Before building Custom Part: list Alex's last 20 "I need a part" jobs and the ten `create.fill-template` eval cases, mark which the G5 catalog, Custom Part, or neither covers |
| Fill doesn't fit Apple's 4,096 tokens | `tokenCount(for:)` on the fill request with the real catalog and Custom Part's manifest, in a unit test on a Mac with Apple Intelligence; if over, choose and fill in two sessions |
| The small models fill badly | The existing eval harness on Apple's model and Qwen, with cases for binding (the model must not write measured settings) |
| Coupons don't predict the full part's fit | Slice 1's five objects: compare coupon verdicts with the full prints |
| One clearance per printer isn't enough (holes vs outside sizes differ on FDM) | The fit test already prints holes, pegs and slides; check whether the three need different values before adding settings |
| App Review reads a program as code | Before B ships: a TestFlight external build with B, which goes through Beta App Review, with review notes describing the program as a part document |
| B's programs pass checks but miss intent | The eight `create.csg-program` eval cases rerun on the real kernel, plus probes on bound features |
| LiDAR used where it can't decide | Already guarded (the 25 mm rule); Make It refuses LiDAR for `x-fit` settings with a hole, shaft or gap kind |

## 8. Decisions for Alex
1. **Make It's direction: A with the fit loop, B later on Lead, C as today.** Recommended.
2. **The order of the first wave:** Fit Test and Box with or before Text, since slice 1 needs both and the fit test's clearance feeds every generator. Recommended; it changes the order of 2026-12-18 (Text first).
3. **A Custom Part generator** (a block, plate or cylinder with holes, slots and pockets) as the on-device answer for replacement parts, after G5. Recommended. It supersedes Block and Spacer rather than rebuilding them; say if that crosses the "don't rebuild the basic shapes" ruling.
4. **Measurements bind by the manifest, never by the model** (`x-measure`, `x-fit`, `bind`). Recommended.
5. **Apple's Private Cloud Compute model** as a Lead provider for B, so Lead doesn't need an API key: treat as cloud and opt-in under D-24, and spike its context size and terms before deciding. Recommended to spike, not to build yet.
6. **Calipers first for fit-critical sizes:** Make It asks for calipers or a ruler for holes, shafts and gaps, and says plainly why LiDAR can't. Recommended (it extends today's rule).
7. **Scan's feature fitting** (C): defer until A and B are in use. Recommended.

## What it changes
If accepted:
- **D-09** (model creation): templates become generators (already D-61); the free-form path is `csg-program` on Lead with the person's key, evaluated on the device, before or instead of the hub's OpenSCAD loop; PCC stays a candidate.
- **D-45** (Create): Make It is defined: a generator chosen and filled from the capture, fit-critical sizes from calipers, a coupon and a fit answer; readings record what they mate with.
- **D-51** (AI): models never write measured values; `create.fill-generator` drops bound settings from its output; `create.csg-program` gains `bind`; on-device models never write programs (as today).
- **D-61** (generators): `x-measure` and `x-fit` in the manifest; probes and coupons from the core; Custom Part; Fit Test and Box moved up.
- **Create's screens:** the overhaul's Create spec, where Make It is on hold, gets the generator sheet (preview with sized labels, the form, *Print a fit check*, *Print*) and the fit answer after a print; the typing page's shape menu and starter chips come from the catalog.
- **forge `docs/plans/generators.md`:** G3 includes Make It's flow; G5 starts with Fit Test and Box and adds Custom Part; G7 adds `bind` and probes; G2's parity step drops (already Alex's ruling).
- **This repo:** [`features/create.md`](../features/create.md) *Making a part* and [`features/ai.md`](../features/ai.md) *In Create* are rewritten when slice 1 lands.

## Gaps
- **Not read through git:** forge and ViewportKit were read from GitHub's `main` and `feat/generators` over the web (my shell runs only this worktree's git), so I read summaries, not every line. `Context`'s fields (whether it carries `fit_clearance`) weren't visible.
- **Not read:** `TypingPage.swift`, `CaptureSession.swift`, CaptureKit's measuring and `Reconstruction`, and MeshKit's sources; I relied on [`features/create.md`](../features/create.md), which describes them.
- **Unconfirmed:** Foundation Models' context size on iOS 27 (TN3193 says 4,096; read `contextSize`); PCC's context, quotas and terms; Object Capture's accuracy on the phone's own reconstruction; whether App Review has ever ruled on a model-written part document (no precedent found; §3.1 is my reading of the rules).
- **What would change my pick:** if the coverage check (§7) shows the G5 catalog plus Custom Part covers under half of real jobs, B moves up and G7 should come forward; if Apple's model can't fill within 4,096 tokens and Qwen fills badly, A's AI step becomes Lead-only and words plus the form carry Help.

## Sources
- Apple, [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) 2.5.2, 4.7, 5.1.2(i), last updated October 16, 2026.
- Apple, [Developer Program License Agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/) §3.3.1(B) and (C).
- Apple, [BrowserEngineKit](https://developer.apple.com/documentation/browserenginekit) (JIT for alternative browser engines, EU and Japan).
- Apple, [TN3193: Managing the on-device foundation model's context window](https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window); [Managing the context window](https://developer.apple.com/documentation/foundationmodels/managing-the-context-window); [`SystemLanguageModel`](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel).
- Apple, [Increased Memory Limit entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.kernel.increased-memory-limit).
- Luetzenburg, Kroon & Bjørk 2021, [Evaluation of the Apple iPhone 12 Pro LiDAR](https://www.nature.com/articles/s41598-021-01763-9), *Scientific Reports*.
- Erland & Gaulton 2026, [A comparison of lidar accuracy across iPhone models](https://www.tandfonline.com/doi/full/10.1080/2150704X.2026.2720055), *Remote Sensing Letters*.
- [Frame-to-frame precision of smartphone LiDAR scene depth at close range](https://zenodo.org/records/24406765), Zenodo.
- Hurst, Franklin & Johnson 2024, [Assessment of Apple's object capture photogrammetry API](https://journals.plos.org/plosone/article?id=10.1371%2Fjournal.pone.0314560), *PLOS ONE*.
- Xie & Ju, [Text-to-CadQuery](https://arxiv.org/abs/2505.06507); [CAD-Coder (image to CadQuery)](https://arxiv.org/pdf/2505.14646); [CAD-Coder (text, NeurIPS 2025)](https://proceedings.neurips.cc/paper_files/paper/2025/file/564a224e88f2490f3c1deaae877d37e3-Paper-Conference.pdf).
- Zoo and Adam: [Zoo Text-to-CAD review](https://www.getleo.ai/blog/zoo-text-to-cad-review); [Adam (CADAM)](https://www.developersdigest.tech/blog/adam-ai-cad-yc-w25-open-source-text-to-cad); [Haizol's test of seven tools](https://www.haizol.com/blog/best-text-to-cad-ai-tools) (secondary sources).
- Image to 3D: [Meshy's own guide](https://www.meshy.ai/blog/best-ai-tools-for-3d-printing); [All3DP's test of free generators](https://all3dp.com/1/do-free-text-to-3d-model-generators-really-work-we-tested-3-of-them/); [All3DP on Tripo H3.5](https://all3dp.com/4/tripos-new-h3-5-aims-for-sharper-lettering-and-faces-with-less-cleanup-before-printing/).
- forge `main`: D-09, D-24, D-36, D-38, D-45, D-51, D-61; `docs/plans/generators.md`; `docs/research/generators.md`; `spec/csg-program.schema.json`; `ai/create.fill-generator.json`. ViewportKit `feat/generators`: `rust/crates/viewportkit-generators/src/lib.rs`.
