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

**What it carries inside:** each project whose code is in the framework has a row in [`third-party.json`](../../third-party.json), at `VERSION`'s commit, and its text in [`Notices/`](../../Packages/ForgeLocalModel/Sources/ForgeLocalModel/Notices), which Settings › About › Licenses shows. Moving `LLAMA_COMMIT` fails `LicensesTests` until those rows name the new commit. Before you change them, in llama.cpp at that commit:
1. Look at what the framework is built from: the libraries its `build-xcframework.sh` links, and `vendor/`.
2. Search `src`, `ggml/src`, `ggml/include`, `tools/mtmd` and `vendor` for "copyright", "license", "public domain" and "adapted", "ported", "borrowed", "copied" or "taken from".
3. Add, change or remove rows, and read every text again at its source, word for word. The end of `llama-cpp.txt` holds Pillow's notice, and the llama.cpp row's `notes` name what has no row.
