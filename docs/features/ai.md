# AI: one set of instructions, the model the person picks

**Status:** Current · **Updated:** 2026-12-23 · [h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428)

First built for forge D-51 in [forge-ios#38](https://github.com/h3ckman/forge-ios/issues/38). Shared content in `forge`: `ai/` (instruction sets, eval sets, their JSON Schemas; the standards we follow are in its README), `design/templates/` (AI's part templates) and `spec/csg-program.schema.json`.

Every AI feature is written once as data: system instructions, the tools it may call, the input document it gets, the output schema it must fill, and examples. The app runs it on whichever provider the person chose. The model proposes; the app checks the answer and the person decides what to keep. No model writes geometry: in Create it proposes a template and sizes, the person keeps or clears each size, and Make It builds the part with Sampo3D's generators ([`create.md`](create.md#making-a-part)).

## Providers
| Provider | Type | Where requests go | Turned on |
|---|---|---|---|
| **Automatic** (the default) | Thingforge's on-device model where it's downloaded and the device fits it (the same answers on iOS and Android), else Apple's, else no AI | Nowhere | Settings › AI |
| **Apple on device** | `OnDeviceProvider` (`ForgeAIApple`, Foundation Models) | Nowhere: the model runs on the device (D-24) | When Apple Intelligence is on |
| **Thingforge on-device model** | `LlamaProvider` (`ForgeLocalModel`): Qwen3.5 2B in llama.cpp with Metal, grammar-constrained | Nowhere | After the one-time download in Settings › AI (1.2 GB) |
| **Claude, with your API key** | `AnthropicProvider` (`ForgeAI`) | Straight from the device to `api.anthropic.com`, billed to the person's Anthropic account. No Thingforge relay | Settings › AI › Advanced › *Use Claude with Your API Key*, after pasting a key |
| An OpenAI account or a compatible server | `OpenAIProvider` (`ForgeAI`): Chat Completions at any base URL (OpenAI, Azure OpenAI, Ollama, LM Studio, the hub) | That server only | Adapter and evals only; not in Settings yet |
| **No AI** | — | Nothing is sent; every feature works without AI | Settings › AI |

The app holds `any AIProvider` (`AIServices.provider(for: feature)`) and asks for `capabilities()` (available or why not, context size, tool calls, structured output, images), never for a type. `AIServices.tier` caps Create's AI control: on device → Help, Claude → Lead, neither ready → Off.

**On device:** the output schema becomes a `DynamicGenerationSchema` (guided generation, so the model can only produce the document's shape; properties are generated in schema order, the template before its values), and each instruction-set tool a Foundation Models `Tool` that calls the app's handler. Not available (no Apple Intelligence, model downloading, device not eligible) is reported in Settings and the AI control stays at Off.

**Thingforge on-device model** (forge D-51, [forge-ios#42](https://github.com/h3ckman/forge-ios/issues/42)): one small, permissively licensed model for devices without Apple Intelligence, picked on the eval sets ([comparison](../reports/ai/local-model-comparison.md)). How it runs:
- **Runtime:** llama.cpp b13146 (MIT, [`third_party/llama.cpp`](../../third_party/llama.cpp/README.md)) as an XCFramework built with llama.cpp's own script (iOS, Simulator, macOS), without its picture and sound part, on Thingforge's GitHub release; `LlamaRuntime` is an actor on its own serial queue (never the main thread), one request at a time, streaming text as it's sampled, checking cancellation between tokens and batches. The context stays loaded between calls and only the new part of a prompt is decoded: models with an attention cache drop their tail, recurrent and hybrid ones (Qwen3.5 is hybrid) restore a checkpoint taken after the system message.
- **Grammar, not trust:** every reply is sampled under a GBNF grammar built from the instruction set's schemas (`GBNF`, `ConstrainedToolLoop` in portable `ForgeAI`, so Android can run the same file the same way): a tool call whose input fits that tool's schema, or the answer document. No provider-specific tool-call format.
- **Prescriptive for small models** (`AIGuidance`, D-51): a feature can make the app sequence the steps and narrow each reply. For `create.fill-template`: read a template first (its id chosen from the list), then answer for that template only, questions first, then each of its parameters in order with the right kind of value in range (`default` for untouched ones, which the app drops); lengths in inches, feet or centimeters are converted by plain parsing (`Lengths`) before the model reads the description; a `fit: none` answer becomes no template. Cloud providers ignore the guidance.
- **Delivery** (`LocalModelStore`): never in the app binary; released assets `llama-b13146` and `forge-model-1` on this repo. An Apple-hosted Background Assets pack when the build declares one (`BAHasManagedAssetPacks`), otherwise Thingforge's own GitHub release (`forge-model-1`, no third-party host, D-24): resumable (resume data kept next to the file), Low Data Mode respected, cellular only when the person allows it, held in Low Power Mode unless they tap *Download now*, SHA-256 checked before first use, kept in Application Support out of backups. Settings › AI shows name, size, progress, delete.
- **Memory** (`MemoryBudget`, `LocalModelHost`): before loading, `os_proc_available_memory` must cover the model's footprint plus 300 MB; devices under 3.5 GB of RAM (3 GB iPhones) get a plain "not enough memory" instead of a download button. The model unloads under memory pressure and while a slice runs (the plate posts `forgeSlicingWillStart`/`DidEnd`) and loads again on the next request. The increased-memory-limit entitlement isn't used: the measured footprint (about 440 MB above the app's, with the weights mapped from the file) doesn't need it.
- **One family, up to two sizes** (D-51): `LocalModel.packs`, smallest first, and `forDevice` picks the largest the device's memory allows, each pack its own Background Assets pack and release file. Configured now: Qwen3.5 2B for every device (its 4B scored no better).
- **First use, not launch:** with Automatic and no model yet, Create's AI level stays usable; the first suggestion asks *Download Thingforge's on-device model?* with its size, and answers with Apple's model meanwhile where it can. Without either, every no-AI path works as before.
- **Labels** name the model: "Suggested by AI: Thingforge on-device model (Qwen3.5 2B). Nothing left this device." Settings › About › Licenses carries llama.cpp's license, those of the projects inside it (AI Libraries), and the model's.
- **Simulator:** it builds, and the provider says it runs on iPhone, iPad and Mac only.

**Claude:** the Messages API with JSON outputs (`output_config.format`), the tools as strict client tools, a tool loop of at most six rounds, the system prompt cached, effort `medium`, and server-side refusal fallback (`fallbacks: "default"`). Default model `claude-opus-5-5`. Requests leave the device only after the person chooses Claude and adds a key; Settings says so in plain words, and every result's AI label names Claude and says it was sent. **OpenAI-compatible:** `response_format` with a strict `json_schema` and strict function tools. Strict mode wants every property in `required`, so `JSONSchema.forStrictMode` sends optional ones as nullable and `removingNulls` strips them from the answer before the app's check. `max_completion_tokens` for OpenAI itself, `max_tokens` for compatible servers; no key needed for a local server. Gemini would be one more adapter. Instruction files stay provider-neutral: optional `providerNotes` add a line or two for one provider family.

**Tools** are shaped like MCP tools (`name`, `description`, `inputSchema`), so they can later be offered to outside assistants over the Model Context Protocol (not built).

**Keys:** `KeychainKeyStore`, one generic password per provider, *when unlocked, this device only*, never synced. Not in files, defaults, logs, or the repo. The eval command reads a key from the environment for one run.

## Instruction sets as data
Copied from forge into `Packages/ForgeAI/Sources/ForgeAI/Content/` by `Packages/ForgeAI/sync-content.sh` (the copy is committed; `Content/SOURCE` names the forge commit). Format: forge `ai/README.md` and `ai/spec/`.

**`create.fill-template`** (the first): from a description, measurements in mm, and facts read off photos, choose one of seven part templates (box with lid, wall hook, L bracket, round spacer, cable clip, round holder, knob) and propose parameter values, each with a basis (measured, described, photo, inferred, default), plus up to three questions. Tools: `get_template` (a template's parameters, ranges and defaults) and `to_millimeters` (unit conversion, so the model never does arithmetic). AI levels add a line each: Help fills gaps and prefers asking; Lead drafts everything.

**What the app does with an answer** (`FilledTemplate`): unknown parameters are ignored, values clamped to their ranges, integers rounded, wrong types replaced by defaults, a value claimed as measured that matches no measurement relabeled as AI's, and the template's rules checked (a spacer's hole smaller than its outside). Each change is listed under *Thingforge adjusted*; a broken rule blocks the check. The templates are AI's vocabulary, not what Make It builds: their lengths become sizes in the draft, and only Make a Part's shapes are built.

**`create.csg-program`** (larger models only: it needs 32k context, so it's never offered on the on-device model): the model designs a part from scratch, or edits a scan or imported model, as a **CSG program**, a flat JSON list of nodes (forge `spec/csg-program.schema.json`):
- solids: box, cylinder (and cone), sphere, extrude and revolve of a polygon, text, and `mesh` (a file in the project, by path and SHA-256);
- steps: translate, rotate, scale, resize (to a measured size), mirror, planeCut (a flat base);
- booleans: union, difference, intersection;
- named `parameters` with ranges, and fields that are numbers or arithmetic expressions over them (`width - 2 * wall`), evaluated by a small parser, never as code.

`CSGChecker` checks the structure (unique ids, children exist, no cycles), parameters and expressions, each op's fields, meshes against the project's files, and the bounding box against the bed, then resolves the program into a `CSGNode` tree for a `GeometryKernel`. The model gets the same checks through the `check_program` tool and fixes what it reports before answering. `BoundsKernel` computes only bounding boxes; no kernel builds a mesh from a program yet, and nothing in the app's screens offers this feature.

## In Create
With the draft's AI level at Help or Lead, a model ready and a description typed, the typing page shows **Suggest Values** ([`create.md`](create.md#the-typing-page)); Describe It's Make It runs it too. The sheet ("Suggested template") shows the template, each value with its origin (*measured*, *AI, from your words*, *AI-inferred*, *default*), what Thingforge adjusted, anything that needs fixing, the model's questions and the sizes still wanted, and the AI label ("Suggested by AI: Apple on device. Nothing left this device."). With Claude it first says the description and measurements are being sent. Lengths are in the person's unit. The check (**Use values** to VoiceOver) adds the lengths AI chose to the draft as AI-inferred readings that name the model (`DimensionReading.aiProvider`, shown as "45.0 mm, AI-inferred, Apple on device"), each in its row with *Keep* and *Clear* until the person decides; measured sizes are never touched, and defaults aren't added. Make It then builds the part from Make a Part's shape and these sizes; AI doesn't pick the shape or a generator.

## Evals
One eval set per feature in forge `ai/evals/` (inputs and checks on the structured output). `create.fill-template` has ten cases, from Alex's real projects and the templates' parts; `create.csg-program` has eight (a box, a measured spacer, a hook, the drill-bit holder, a dice-tower segment, a sign, a scan given a flat base, a part too big for the bed). Each feature judges its own checks (`EvalFeature`).

- **CI** (`swift test` in `Packages/ForgeAI`, also on Linux): for `create.fill-template` a stub provider answers each case from its own checks, so every case must be satisfiable within the schema, the templates' ranges and the app's validation, and stubs that answer badly must fail; for `create.csg-program` the instruction set's examples must pass the checker and every case's checks must be ones the judge knows. The on-device test runs the eval set where Apple Intelligence is available and otherwise checks that the provider explains why not.
- **By hand**, writing a report like the slicer conformance kit's (Markdown and JSON):

```bash
cd Packages/ForgeAI && ANTHROPIC_API_KEY=… swift run forge-ai-eval --provider claude --out ../../docs/reports/ai
```

```bash
cd Packages/ForgeAI && swift run forge-ai-eval --provider on-device --out ../../docs/reports/ai
```

Thingforge's on-device model, on a Mac with the model file (Metal; outside Claude's sandbox):

```bash
cd Packages/ForgeLocalModel && swift run -c release forge-local-eval --forge-model <path>/Qwen3.5-2B-Q4_K_M.gguf --out ../../docs/reports/ai
```

`--model-file <gguf> --name <name>` (with `--assistant-prefix`/`--system-suffix`) runs any other GGUF the same way; the report adds load time, memory and tokens per second. `ForgeLocalModel`'s own tests (CI, macOS) use a stub runtime and a fake download source.

Add `--feature create.csg-program` for the second set, and `--provider openai --model <id>` (with `OPENAI_API_KEY`, or `--base-url` for a local server) for the OpenAI adapter. The Claude run makes paid requests on the key owner's account (ten cases, one to three requests each). The on-device run needs a Mac on macOS 27 with Apple Intelligence on.

## Not built yet
- Thingforge's on-device model measured on a 4 GB iPhone (footprint, speed, battery); the Apple-hosted asset pack set up in App Store Connect; Apple's model's own eval run, which Automatic would then use per feature.
- AI picking and filling a generator (Describe It fills Make a Part's sizes today); a mesh kernel for CSG programs, and `create.csg-program` in Create's screens. AI that writes a whole generator is AI-made content under Apple's guideline 1.2 ([`../store/plug-ins-and-generated-content.md`](../store/plug-ins-and-generated-content.md)).
- OpenAI-compatible accounts and servers in Settings › AI.
- Photos: neither provider gets images yet (`photoFacts` is empty until something reads facts off photos; Foundation Models takes image attachments on iOS 27).
- A chat behind *Guide Me*, Lead's own flow, AI corrections of LiDAR readings (D-45).
- The other features in D-51: printer doctor (D-50), profile help (D-44), guidance answers (D-49).
- Apple's Private Cloud Compute model (`PrivateCloudComputeLanguageModel`, iOS 27) as a provider.
- A CI check of the content copy against forge, like the tokens'.
