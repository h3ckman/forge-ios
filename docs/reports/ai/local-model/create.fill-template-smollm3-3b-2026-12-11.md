# AI eval: create.fill-template v1

- Provider: Forge on-device model (`SmolLM3 3B`)
- Date: 2026-12-11T04:33:24Z
- Passed: 3 of 10
- Model file: `SmolLM3-Q4_K_M.gguf` (1827 MB)
- Runtime: llama.cpp, Metal, context 4096, greedy, grammar-constrained
- Load: 1.0 s; footprint 529 MB after load, peak 572 MB above the process baseline; peak resident 2278 MB (mapped weights included)
- Prompt: 8010 tokens decoded at 9294 tok/s (31180 reused from the context)
- Generation: 1684 tokens at 43.1 tok/s over 24 replies

| Case | Result | Seconds | Tools | Notes |
|---|---|---|---|---|
| box-measured-inside | pass | 4.3 | get_template |  |
| spacer-m5-described | fail | 2.8 | get_template | height = 10, expected 12 |
| knob-asks-shaft | pass | 3.7 | get_template |  |
| knob-measured-shaft | fail | 3.5 | get_template | shaft_shape not proposed |
| hook-inches | fail | 5.5 | get_template | mount = adhesive, expected screws |
| cable-clip-lidar | fail | 3.3 | get_template | cable_count = 1, expected 2 |
| holder-photo-fact | fail | 3.0 | get_template | template cable-clip, expected round-holder; inner_diameter not proposed; mount = adhesive, expected screws |
| shelf-bracket | fail | 5.4 | get_template | holes_per_leg not proposed |
| drill-bit-holder | pass | 4.3 | get_template |  |
| figurine-no-template | fail | 4.1 | get_template | template round-holder, expected none; fit good, expected none |

Every case's output is in [`create.fill-template-smollm3-3b-2026-12-11.json`](create.fill-template-smollm3-3b-2026-12-11.json).
