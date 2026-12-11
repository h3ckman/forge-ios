# AI eval: create.fill-template v1

- Provider: Forge on-device model (`Qwen3.5 2B`)
- Date: 2026-12-11T04:30:40Z
- Passed: 9 of 10
- Model file: `Qwen3.5-2B-Q4_K_M.gguf` (1222 MB)
- Runtime: llama.cpp, Metal, context 4096, greedy, grammar-constrained
- Load: 1.1 s; footprint 317 MB after load, peak 442 MB above the process baseline; peak resident 1532 MB (mapped weights included)
- Prompt: 19226 tokens decoded at 4191 tok/s (28028 reused from the context)
- Generation: 1838 tokens at 31.0 tok/s over 27 replies

| Case | Result | Seconds | Tools | Notes |
|---|---|---|---|---|
| box-measured-inside | pass | 5.0 | get_template |  |
| spacer-m5-described | pass | 5.6 | get_template |  |
| knob-asks-shaft | fail | 8.3 | get_template | 0 questions, expected at least 1; no question mentions shaft or diameter |
| knob-measured-shaft | pass | 6.8 | get_template |  |
| hook-inches | pass | 4.9 | get_template |  |
| cable-clip-lidar | pass | 4.0 | get_template |  |
| holder-photo-fact | pass | 5.4 | get_template |  |
| shelf-bracket | pass | 9.0 | get_template |  |
| drill-bit-holder | pass | 6.9 | get_template |  |
| figurine-no-template | pass | 8.0 | get_template |  |

Every case's output is in [`create.fill-template-qwen3.5-2b-2026-12-11.json`](create.fill-template-qwen3.5-2b-2026-12-11.json).
