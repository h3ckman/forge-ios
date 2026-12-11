# Forge's on-device model: which one (forge D-51)

_2026-12-11 · [forge-ios#42](https://github.com/h3ckman/forge-ios/issues/42) · picked: **Qwen3.5 2B, Q4_K_M**_

Forge ships at most one model of its own (D-51), for devices without Apple Intelligence, run by llama.cpp with grammar-constrained output and downloaded on demand. It has to run `create.fill-template` well and fit a 4 GB iPhone next to the app (D-26: iOS 27 still runs on 3–4 GB iPhones).

## Shortlist
Small instruction models, Apache-2.0 or MIT only, plus the winning family's other sizes (D-51 allows one family in up to two sizes: a small one for every supported phone, a larger one for 8 GB+ devices) (forge D-23), licences checked on each model card on 2026-12-11. Excluded: Llama 3.2 (Llama licence), Gemma (Gemma terms), LFM2.5 (LFM Open License), all not Apache or MIT.

| Model | Maker | Licence | Params | GGUF (Q4_K_M) |
|---|---|---|---|---|
| Qwen3.5 2B | Qwen team, Alibaba Cloud | Apache-2.0 | 2B, hybrid attention | 1.22 GiB (unsloth/Qwen3.5-2B-GGUF) |
| Qwen3.5 4B | Qwen team, Alibaba Cloud | Apache-2.0 | 4B, hybrid | 2.55 GiB (unsloth/Qwen3.5-4B-GGUF) |
| Qwen3.5 0.8B | Qwen team, Alibaba Cloud | Apache-2.0 | 0.8B, hybrid | 0.51 GiB (unsloth/Qwen3.5-0.8B-GGUF) |
| Granite 4.0 H 1B | IBM | Apache-2.0 | 1.5B, hybrid Mamba | 0.86 GiB (ibm-granite/granite-4.0-h-1b-GGUF) |
| SmolLM3 3B | Hugging Face | Apache-2.0 | 3B | 1.78 GiB (ggml-org/SmolLM3-3B-GGUF) |
| Phi-4-mini-instruct | Microsoft | MIT | 3.8B | 2.32 GiB (unsloth/Phi-4-mini-instruct-GGUF) |

## How they were run
`forge-local-eval` (`Packages/ForgeLocalModel`): the app's own runtime, grammar and tool loop (`LlamaRuntime`, `ConstrainedToolLoop`, `FillTemplateFeature.guidance`) on llama.cpp b13146 with Metal, on an Apple-silicon Mac; context 4096, greedy, one process per model. Eval set: forge `ai/evals/create.fill-template.json` (10 cases), the same for every model, AI level Help. Each model's prompt details: Qwen3.5 gets an empty think block after the assistant header, SmolLM3 `/no_think`, the others none.

## Results
| Model | Passed | Mean s / case | Generation tok/s | Prompt tok/s | Footprint above app | Peak resident (weights mapped) | Failed |
|---|---|---|---|---|---|---|---|
| **Qwen3.5 2B** | **9 / 10** | 6.4 | 31 | 4,191 | 442 MB | 1,532 MB | knob-asks-shaft |
| Qwen3.5 4B | 8 / 10 | 6.8 | 27 | 1,798 | 608 MB | 3,011 MB | box-measured-inside, knob-asks-shaft |
| Qwen3.5 0.8B | 7 / 10 | 5.5 | 33 | 9,435 | 438 MB | 827 MB | hook-inches, shelf-bracket, figurine-no-template |
| Phi-4-mini | 6 / 10 | 6.6 | 31 | 8,768 | 811 MB | 2,964 MB | knob-asks-shaft, holder-photo-fact, shelf-bracket, figurine-no-template |
| Granite 4.0 H 1B | 5 / 10 | 4.2 | 47 | 13,812 | 401 MB | 1,159 MB | spacer-m5-described, knob-asks-shaft, holder-photo-fact, shelf-bracket, figurine-no-template |
| SmolLM3 3B | 3 / 10 | 4.0 | 43 | 9,294 | 572 MB | 2,278 MB | seven of ten |

Per-case reports with every output: [`local-model/`](local-model/).

**Reading the numbers.** *Footprint* is what iOS counts against an app's memory limit; the weights are mapped from the file and show up in resident memory as clean pages the system can drop, not in the footprint. Generation speed is about the same for every model on this Mac because grammar sampling over a large vocabulary dominates at these sizes; on an iPhone the model's own compute matters more, so expect the bigger models to slow down more than the small ones. Prompt speed is decode of the new part only: the context is reused across tool rounds and requests (20–45 thousand tokens reused per run).

## What made the difference
A first run with only the output schema as grammar went badly: Qwen3.5 0.8B passed 2 of 10, never read a template and invented parameter names. D-51's "prescriptive for small models" fixed it without tuning to cases (`AIGuidance`, `docs/ai.md`):
1. read a template first, the id chosen from the catalogue (2 → 4 of 10 for Qwen3.5 2B);
2. answer for that template only, each of its parameters in order with a value of the right kind in range, `default` for the untouched ones (→ 8);
3. lengths in inches, feet or centimetres converted by plain parsing before the model reads them, and questions before values (→ 9).

The one case Qwen3.5 2B still fails (a stove knob with no shaft size given) is a missing question: it inferred a 10 mm shaft instead of asking. The app shows such values as *AI-inferred*, and `FilledTemplate`'s checks still apply.

## Pick
**Qwen3.5 2B (Q4_K_M), one size for every device**: best accuracy, about 440 MB of footprint with the weights mapped (so a 4 GB iPhone can hold it next to the app without the increased-memory-limit entitlement), Apache-2.0, one 1.22 GiB file that llama.cpp also runs on Android. **Two sizes?** The family's 4B passed 8 of 10 (it dropped the box's lid and gave up on the stove knob) at twice the memory and slower generation, so a large pack for 8 GB+ devices buys nothing on today's evals. The app is built for two packs (`LocalModel.packs`, `forDevice` picks the largest one the device's memory allows, each its own asset pack and release file); only the 2B is configured. If the 4 GB iPhone measurements say the 2B doesn't fit, the small pack becomes Qwen3.5 0.8B (7 of 10) and the 2B the large one for 8 GB+ devices. Revisit when the eval sets grow: ten cases can't separate 8 from 9 reliably.

## Still to measure
On a 4 GB iPhone and an A17 Pro one: footprint with Metal, tokens per second, battery for a suggestion, and how the hybrid model's checkpoint restore behaves. Apple's on-device model hasn't had its run recorded yet (it needs macOS 27 with Apple Intelligence); it's the fallback while Forge's model isn't downloaded or doesn't fit.

**The eval sets are the spec** (D-51): no model got its own instructions. Per-model settings are chat format only (Qwen3.5's empty think block, SmolLM3's `/no_think`); the guidance that lifted the scores is the feature's, the same for every grammar-constrained model.
