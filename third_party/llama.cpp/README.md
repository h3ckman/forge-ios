# llama.cpp

Runs Forge's on-device model ([`Packages/ForgeLocalModel`](../../Packages/ForgeLocalModel), forge D-51). Upstream: <https://github.com/ggml-org/llama.cpp>, **MIT** ([`LICENSE`](LICENSE), shown in Settings › About › Licenses). MIT is on forge D-23's list of licences the apps may link.

| | |
|---|---|
| Version | tag `b13146`, commit `ade310008647ae40fd48287d0eab6563c061fc31` ([`VERSION`](VERSION)) |
| How it's built | llama.cpp's own `build-xcframework.sh` for iOS device, iOS Simulator and macOS, Metal embedded, through [`build-xcframework.sh`](build-xcframework.sh) here |
| Where the binary lives | Forge's GitHub release `llama-b13146` (`llama-b13146-forge.xcframework.zip`); `ForgeLocalModel/Package.swift` pins its URL and SwiftPM checksum. Never in git |
| What we use | the C API in `llama.h`: model and context, tokenizer, the model's own chat template, `llama_batch_ext` + `llama_process`, sampler chains with `llama_sampler_init_grammar` (GBNF), memory removal and per-sequence state for context reuse |

**Why our own build:** llama.cpp's release XCFramework has iOS-device and macOS slices but no simulator slice, and Xcode refuses an XCFramework with no slice for the platform it builds, even when nothing imports it. The app's CI builds and tests in the simulator, where the provider reports itself unavailable (`LocalModelHost.platformReason`).

**Updating:** change `VERSION` (tag, commit, zip name, URL), run `./build-xcframework.sh`, put the zip on a new release named after the tag, update the URL and checksum in `Package.swift`, then run the eval set again (`swift run -c release forge-local-eval --forge-model <gguf>` in `Packages/ForgeLocalModel`) and record the report in `docs/reports/ai/`. Then look again at what the framework carries, below. The C API moves between releases (`llama_decode` became `llama_process` before this tag), so expect small changes in `LlamaRuntime.swift`.

## What it carries inside
**The rule:** code or data copied, ported or translated from another project gets a row in [`third-party.json`](../../third-party.json), at `VERSION`'s commit, and its text in [`Notices/`](../../Packages/ForgeLocalModel/Sources/ForgeLocalModel/Notices), which Settings › About › Licenses shows. Code llama.cpp's authors wrote themselves to follow an algorithm, a paper or another program, often beside a "ref:" link, gets none.

Moving `LLAMA_COMMIT` fails `LicensesTests` until those rows name the new commit. Before you change them:
1. **Check out llama.cpp at `LLAMA_COMMIT`.** GitHub's code search reads only the default branch.
2. **Look at what the framework is built from:** the libraries its `build-xcframework.sh` links, and `vendor/`.
3. **Search it,** from the checkout's root (about 560 lines at b13146), and compare what could be a copy with its origin:

   ```bash
   rg -n -i 'copyright|licen[sc]e|public domain|(adapted|ported|borrowed|copied|taken|translated) from|port of|based on|generated (with|by|from)|\bref:|https?://(github\.com|gitlab\.com|huggingface\.co|raw\.githubusercontent\.com)/' src ggml/include ggml/src/*.* ggml/src/ggml-{blas,cpu,metal} tools/mtmd vendor/{hash,miniaudio,stb}
   ```
4. **Add, change or remove rows,** and read every text again at its source, word for word. The end of `llama-cpp.txt` holds Pillow's notice, whose license the kit's table doesn't know.

**The limit:** a search by words doesn't find a translation that names nobody. InternVL's and LLaVA's code here was found by comparing it with theirs.

**Looked at in b13146, and without a row:**
- **MiniCPM-V's picture slicing:** [given to llama.cpp by its own authors](https://github.com/ggml-org/llama.cpp/pull/7599).
- **KoboldCpp's DRY repetition filter:** its author [agreed](https://github.com/ggml-org/llama.cpp/pull/9702#issuecomment-2423162474).
- **[whisper.cpp](https://github.com/ggml-org/whisper.cpp/blob/master/LICENSE):** the same authors and license text as llama.cpp.
- **OpenVINO's function in `ggml/src/ggml-cpu/vec.h`:** only for processors with SVE, so not in an Apple build.
- **`vendor/sheredom/subprocess.h`:** only for video, which the build leaves out.
- **SHA-1 (Steve Reid), SHA-256 (Igor Pavlov) and the Z-algorithm:** public domain.
- **SentencePiece, Hugging Face's tokenizers, OpenAI's Whisper, PyTorch, Segment Anything, SigLIP, Cohere's and Step3-VL's tiling, Fish Audio's sampler and the model files' network definitions:** llama.cpp's own code beside a "ref:" link.
