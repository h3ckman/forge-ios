# AI eval: create.fill-template v1

- Provider: Forge on-device model (`Qwen3.5 0.8B`)
- Date: 2026-12-11T04:31:45Z
- Passed: 7 of 10
- Model file: `Qwen3.5-0.8B-Q4_K_M.gguf` (508 MB)
- Runtime: llama.cpp, Metal, context 4096, greedy, grammar-constrained
- Load: 0.6 s; footprint 317 MB after load, peak 438 MB above the process baseline; peak resident 827 MB (mapped weights included)
- Prompt: 13194 tokens decoded at 9435 tok/s (20482 reused from the context)
- Generation: 1778 tokens at 32.9 tok/s over 20 replies

| Case | Result | Seconds | Tools | Notes |
|---|---|---|---|---|
| box-measured-inside | pass | 8.5 | get_template | adjusted: wall: 2 matches no measurement; marked as AI's |
| spacer-m5-described | pass | 5.7 | get_template |  |
| knob-asks-shaft | pass | 7.1 | get_template |  |
| knob-measured-shaft | pass | 5.1 | get_template |  |
| hook-inches | fail | 5.2 | get_template | template knob, expected wall-hook; hook_width not proposed; mount not proposed |
| cable-clip-lidar | pass | 4.4 | get_template | adjusted: cable_count: 2 matches no measurement; marked as AI's; adjusted: base_width: 12 matches no measurement; marked as AI's |
| holder-photo-fact | pass | 4.9 | get_template |  |
| shelf-bracket | fail | 5.7 | get_template | holes_per_leg = 2, expected 3 |
| drill-bit-holder | pass | 3.9 | get_template |  |
| figurine-no-template | fail | 4.7 | get_template | template box-with-lid, expected none; fit good, expected none |

Every case's output is in [`create.fill-template-qwen3.5-0.8b-2026-12-11.json`](create.fill-template-qwen3.5-0.8b-2026-12-11.json).
