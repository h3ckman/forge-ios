# AI: one set of instructions, the model the person picks

_Status: first version built (forge D-51, [forge-ios#38](https://github.com/h3ckman/forge-ios/issues/38)), 2026-12-11. Shared content in `forge`: `ai/` (instruction sets, eval sets, their JSON Schemas) and `design/templates/` (Create's templates)._

Every AI feature is written once as data: system instructions, the tools it may call, the input document it gets, the output schema it must fill, and examples. The app runs it on whichever provider the person chose. The model proposes; the app checks the answer and the person decides what to keep. No model writes geometry: in Create it proposes a template and parameter values, and the geometry engine builds the part from them.

## Providers
| Provider | Type | Where requests go | Turned on |
|---|---|---|---|
| **Apple on device** | `OnDeviceProvider` (`ForgeAIApple`, Foundation Models) | Nowhere: the model runs on the device (D-24) | The default, when Apple Intelligence is on |
| **Claude, with your API key** | `AnthropicProvider` (`ForgeAI`) | Straight from the device to `api.anthropic.com`, billed to the person's Anthropic account. No Forge relay | Settings › AI, after pasting a key |
| Forge's subscription, the hub | — | Later (D-38, D-24) | — |

The app holds `any AIProvider` (`AIServices.provider`) and asks for `capabilities()` (available or why not, context size, tool calls, structured output, images), never for a type. `AIServices.tier` caps Create's AI control: on device → Help, Claude → Lead, neither ready → Off.

**On device:** the output schema becomes a `DynamicGenerationSchema` (guided generation, so the model can only produce the document's shape; properties are generated in schema order, the template before its values), and each instruction-set tool a Foundation Models `Tool` that calls the app's handler. Not available (no Apple Intelligence, model downloading, device not eligible) is reported in Settings and the AI control stays at Off.

**Claude:** the Messages API with JSON outputs (`output_config.format`), the tools as strict client tools, a tool loop of at most six rounds, the system prompt cached, effort `medium`, and server-side refusal fallback (`fallbacks: "default"`). Default model `claude-opus-5-5`. Requests leave the device only after the person chooses Claude and adds a key; Settings says so in plain words, and every result's AI label names Claude and says it was sent. Adding OpenAI or Gemini is another `AIProvider` that translates the same `AIRequest`; instruction sets, tools, checks and evals stay as they are.

**Keys:** `KeychainKeyStore`, one generic password per provider, *when unlocked, this device only*, never synced. Not in files, defaults, logs, or the repo. The eval command reads a key from the environment for one run.

## Instruction sets as data
Copied from forge into `Packages/ForgeAI/Sources/ForgeAI/Content/` by `Packages/ForgeAI/sync-content.sh` (the copy is committed; `Content/SOURCE` names the forge commit). Format: forge `ai/README.md` and `ai/spec/`.

**`create.fill-template`** (the first): from a description, measurements in mm, and facts read off photos, choose one of Create's seven templates (box with lid, wall hook, L bracket, round spacer, cable clip, round holder, knob) and propose parameter values, each with a basis (measured, described, photo, inferred, default), plus up to three questions. Tools: `get_template` (a template's parameters, ranges and defaults) and `to_millimeters` (unit conversion, so the model never does arithmetic). AI levels add a line each: Help fills gaps and prefers asking; Lead drafts everything.

**What the app does with an answer** (`FilledTemplate`): unknown parameters are ignored, values clamped to their ranges, integers rounded, wrong types replaced by defaults, a value claimed as measured that matches no measurement relabelled as AI's, and the template's rules checked (a spacer's hole smaller than its outside). Each change is listed under *Forge adjusted*; a broken rule blocks *Use values*.

## In Create (Help mode)
In Hybrid, with the AI control at Help or Lead, a model ready, and a description typed, the describe card shows **Suggest a template**. The sheet shows the template, each value with its origin (*measured*, *AI, from your words*, *AI-inferred*, *default*), what Forge adjusted, the model's questions, and the AI label ("Suggested by AI: Apple on device. Nothing left this device."). **Use values** adds the lengths AI chose to the capture as AI-inferred readings that name the model (`DimensionReading.aiProvider`, shown as "45.0 mm, AI-inferred, Apple on device"); measured dimensions are never touched, and defaults aren't added. Building the part from the template waits for `DesignKit` (Manifold on device, design-pipeline P0).

## Evals
One eval set per feature in forge `ai/evals/` (inputs and checks on the structured output). `create.fill-template` has ten cases, from Alex's real projects and the templates' parts.

- **CI** (`swift test` in `Packages/ForgeAI`, also on Linux): a stub provider answers each case from its own checks, so every case must be satisfiable within the schema, the templates' ranges and the app's validation; stubs that answer badly must fail. The on-device test runs the eval set where Apple Intelligence is available and otherwise checks that the provider explains why not.
- **By hand**, writing a report like the slicer conformance kit's (Markdown and JSON):

```bash
cd Packages/ForgeAI && ANTHROPIC_API_KEY=… swift run forge-ai-eval --provider claude --out ../../docs/reports/ai
```

```bash
cd Packages/ForgeAI && swift run forge-ai-eval --provider on-device --out ../../docs/reports/ai
```

The Claude run makes paid requests on the key owner's account (ten cases, one to three requests each). The on-device run needs a Mac on macOS 27 with Apple Intelligence on.

## Not yet
- Building parts from templates (`DesignKit`, Manifold) and keeping the chosen template in `capture.json`.
- Photos: neither provider gets images yet (`photoFacts` is empty until something reads facts off photos; Foundation Models takes image attachments on iOS 27).
- Describe's chat with AI, Lead's own flow, AI corrections of LiDAR readings (D-45).
- The other features in D-51: printer doctor (D-50), profile help (D-44), guidance answers (D-49).
- Apple's Private Cloud Compute model (`PrivateCloudComputeLanguageModel`, iOS 27) as a provider.
- A CI check of the content copy against forge, like the tokens' (once forge has `ai/`).
