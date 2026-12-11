# AI eval: create.fill-template v1

- Provider: Forge on-device model (`Qwen3.5 4B`)
- Date: 2026-12-11T04:50:14Z
- Passed: 8 of 10
- Model file: `Qwen3.5-4B-Q4_K_M.gguf` (2614 MB)
- Runtime: llama.cpp, Metal, context 4096, greedy, grammar-constrained
- Load: 1.8 s; footprint 302 MB after load, peak 608 MB above the process baseline; peak resident 3011 MB (mapped weights included)
- Prompt: 13182 tokens decoded at 1798 tok/s (20482 reused from the context)
- Generation: 2018 tokens at 26.8 tok/s over 20 replies

| Case | Result | Seconds | Tools | Notes |
|---|---|---|---|---|
| box-measured-inside | fail | 10.1 | get_template | lid not proposed |
| spacer-m5-described | pass | 5.9 | get_template |  |
| knob-asks-shaft | fail | 7.9 | get_template | template none, expected knob |
| knob-measured-shaft | pass | 8.6 | get_template |  |
| hook-inches | pass | 8.7 | get_template |  |
| cable-clip-lidar | pass | 7.2 | get_template |  |
| holder-photo-fact | pass | 7.7 | get_template |  |
| shelf-bracket | pass | 10.1 | get_template |  |
| drill-bit-holder | pass | 7.9 | get_template |  |
| figurine-no-template | pass | 8.7 | get_template |  |

Every case's output is in [`create.fill-template-qwen3.5-4b-2026-12-11.json`](create.fill-template-qwen3.5-4b-2026-12-11.json).
