# llama.cpp

Runs Forge's on-device model ([`Packages/ForgeLocalModel`](../../Packages/ForgeLocalModel), forge D-51). Upstream: <https://github.com/ggml-org/llama.cpp>, **MIT** ([`LICENSE`](LICENSE), shown in Settings › About › Licenses). MIT is on forge D-23's list of licences the apps may link.

| | |
|---|---|
| Version | tag `b13146`, commit `ade310008647ae40fd48287d0eab6563c061fc31` ([`VERSION`](VERSION)) |
| How it's built | llama.cpp's own `build-xcframework.sh` for iOS device, iOS Simulator and macOS, Metal embedded, through [`build-xcframework.sh`](build-xcframework.sh) here. [`no-mtmd.patch`](no-mtmd.patch) changes that script to leave out llama.cpp's picture and sound part (`tools/mtmd`), and the hash library only that part uses: the app never calls it, and it carries much borrowed code |
| Where the binary lives | Forge's GitHub release `llama-b13146` (`llama-b13146-forge-text.xcframework.zip`; `llama-b13146-forge.xcframework.zip` beside it has pictures and sound, for commits before the change); `ForgeLocalModel/Package.swift` pins its URL and SwiftPM checksum. Never in git |
| What we use | the C API in `llama.h`: model and context, tokenizer, the model's own chat template, `llama_batch_ext` + `llama_process`, sampler chains with `llama_sampler_init_grammar` (GBNF), memory removal and per-sequence state for context reuse |

**Why our own build:** llama.cpp's release XCFramework has iOS-device and macOS slices but no simulator slice, and Xcode refuses an XCFramework with no slice for the platform it builds, even when nothing imports it. The app's CI builds and tests in the simulator, where the provider reports itself unavailable (`LocalModelHost.platformReason`).

**Updating:** change `VERSION` (tag, commit, zip name, URL), run `./build-xcframework.sh <work folder>`, put the zip on a new release named after the tag, update the URL and checksum in `Package.swift`, then run the eval set again (`swift run -c release forge-local-eval --forge-model <gguf>` in `Packages/ForgeLocalModel`) and record the report in `docs/reports/ai/`. Then look again at what the framework carries, below. The C API moves between releases (`llama_decode` became `llama_process` before this tag), so expect small changes in `LlamaRuntime.swift`.
- **The work folder can't be inside your home folder,** and the script stops if it is: llama.cpp compiles its source files' full paths into the engine, and the zip is public.
- **If the patch no longer applies,** the script stops. Look at what upstream's `build-xcframework.sh` now builds, links and copies, and draw the patch again so that nothing of `tools/mtmd` is in the engine; `LicensesTests` checks that.
- **A second file for the same tag** goes on the same release under a new name. Never replace or delete a file there: older commits need it.
- **If a feature ever needs pictures or sound,** the patch goes, and the borrowed pieces in that part get rows.

## What it carries inside
**The rule:** code or data copied, ported or translated from another project gets a row in [`third-party.json`](../../third-party.json), at `VERSION`'s commit, and its text in [`Notices/`](../../Packages/ForgeLocalModel/Sources/ForgeLocalModel/Notices), which Settings › About › Licenses shows. Code llama.cpp's authors wrote themselves to follow an algorithm, a paper or another program, often beside a "ref:" link, gets none. A piece that could be argued either way gets a row.

Moving `LLAMA_COMMIT` fails `LicensesTests` until those rows name the new commit. Before you change them:
1. **Check out llama.cpp at `LLAMA_COMMIT`.** GitHub's code search reads only the default branch.
2. **Look at what the framework is built from:** the libraries its `build-xcframework.sh` links, after our patch.
3. **Search it,** from the checkout's root (426 lines at b13146), and compare what could be a copy with its origin:

   ```bash
   rg -n -i 'copyright|licen[sc]e|public domain|(adapted|ported|borrowed|copied|taken|translated) from|port of|based on|reference|\.py\b|generated (with|by|from)|\bref:|https?://(github\.com|gitlab\.com|huggingface\.co|raw\.githubusercontent\.com)/' src ggml/include ggml/src/*.* ggml/src/ggml-{blas,cpu,metal}
   ```
4. **Add, change or remove rows,** and read every text again at its source, word for word. The end of `llama-cpp.txt` holds Pillow's notice, whose license the kit's table doesn't know.

**The limit:** a search by words doesn't find a translation that names nobody. PLaMo 2's tokenizer is one: llama.cpp says nothing of where it comes from. Darts-clone is another: llama.cpp names only a paper. Both were found by comparing the code with theirs.

**Looked at in b13146, and without a row:**
- **KoboldCpp's DRY repetition filter:** its author [gave permission to use it under the MIT license](https://github.com/ggml-org/llama.cpp/pull/9702#discussion_r1805786189).
- **Adaptive-p sampling:** [given to llama.cpp by ddh0](https://github.com/ggml-org/llama.cpp/pull/17927), who credits MrJackSpade with the idea and the first version, written in a copy of llama.cpp.
- **The two "courtesy of" lines in `src/llama-quant.cpp`:** help from ddh0 and AesSedai with [that change to llama.cpp](https://github.com/ggml-org/llama.cpp/pull/15550), whose author thanks both.
- **[whisper.cpp](https://github.com/ggml-org/whisper.cpp/blob/master/LICENSE):** the same authors and license text as llama.cpp.
- **The Z-algorithm in `src/llama-sampler.cpp`:** public domain.
- **The error function in `ggml/src/ggml-metal/kernels/common.h`:** a formula from Abramowitz and Stegun's handbook, by way of [John D. Cook's page](https://www.johndcook.com/blog/python_erf/), which says "This code is in the public domain" ([archived copy](https://web.archive.org/web/20250121115639/https://www.johndcook.com/blog/python_erf/)).
- **PyTorch's resize, in `ggml/src/ggml-cpu/ops.cpp` and `ggml/src/ggml-metal/kernels/upscale.metal`:** ggml's own loops. The sums they share with PyTorch, which source pixels count and how much, are [Pillow's](https://github.com/python-pillow/Pillow/blob/6812205f18ca4ef54372e87e1a13ce4a859434df/src/libImaging/Resample.c#L190-L253), and [PyTorch says it took its filter from Pillow](https://github.com/pytorch/pytorch/blob/v2.0.0/aten/src/ATen/native/cpu/UpSampleKernel.cpp#L1144-L1146). So Pillow's notice stays in `llama-cpp.txt`.
- **Segment Anything's two steps in `ggml/src/ggml-cpu/ops.cpp`:** ggml's own loops.
- **PLaMo-3's splitting step, Kimi K2's word splitter and RWKV's tokenizer:** llama.cpp's own code, after a rule that's described.
- **text-generation-webui:** only two parameter names are the same.
- **The model files' network definitions:** llama.cpp's own code beside a "ref:" link.
- **OpenVINO's function in `ggml/src/ggml-cpu/vec.h`, KleidiAI's code and `ggml-sycl.h`:** not in an Apple build. OpenVINO's is only for processors with SVE.
