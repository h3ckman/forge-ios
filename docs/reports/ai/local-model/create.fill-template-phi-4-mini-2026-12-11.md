# AI eval: create.fill-template v1

- Provider: Forge on-device model (`Phi-4-mini`)
- Date: 2026-12-11T04:34:05Z
- Passed: 6 of 10
- Model file: `Phi-4-mini-instruct-Q4_K_M.gguf` (2376 MB)
- Runtime: llama.cpp, Metal, context 4096, greedy, grammar-constrained
- Load: 1.4 s; footprint 617 MB after load, peak 811 MB above the process baseline; peak resident 2964 MB (mapped weights included)
- Prompt: 8063 tokens decoded at 8768 tok/s (23938 reused from the context)
- Generation: 2002 tokens at 30.8 tok/s over 20 replies

| Case | Result | Seconds | Tools | Notes |
|---|---|---|---|---|
| box-measured-inside | pass | 7.4 | get_template |  |
| spacer-m5-described | pass | 4.1 | get_template |  |
| knob-asks-shaft | fail | 7.4 | get_template | 0 questions, expected at least 1; no question mentions shaft or diameter |
| knob-measured-shaft | pass | 6.7 | get_template |  |
| hook-inches | pass | 6.8 | get_template |  |
| cable-clip-lidar | pass | 5.1 | get_template |  |
| holder-photo-fact | fail | 6.1 | get_template | template l-bracket, expected round-holder; inner_diameter not proposed; mount not proposed; adjusted: leg_a: 40 matches no measurement; marked as AI's; adjusted: leg_b: 40 matches no measurement; marked as AI's |
| shelf-bracket | fail | 7.7 | get_template | holes_per_leg not proposed |
| drill-bit-holder | pass | 6.3 | get_template |  |
| figurine-no-template | fail | 8.6 | get_template | template round-holder, expected none; fit good, expected none; adjusted: inner_diameter: 38 matches no measurement; marked as AI's |

Every case's output is in [`create.fill-template-phi-4-mini-2026-12-11.json`](create.fill-template-phi-4-mini-2026-12-11.json).
