# AI eval: create.fill-template v1

- Provider: Forge on-device model (`Granite 4.0 H 1B`)
- Date: 2026-12-11T04:32:41Z
- Passed: 5 of 10
- Model file: `granite-4.0-h-1b-Q4_K_M.gguf` (859 MB)
- Runtime: llama.cpp, Metal, context 4096, greedy, grammar-constrained
- Load: 0.5 s; footprint 294 MB after load, peak 401 MB above the process baseline; peak resident 1159 MB (mapped weights included)
- Prompt: 10046 tokens decoded at 13812 tok/s (45503 reused from the context)
- Generation: 1952 tokens at 47.3 tok/s over 31 replies

| Case | Result | Seconds | Tools | Notes |
|---|---|---|---|---|
| box-measured-inside | pass | 4.4 | get_template | adjusted: wall: 2 matches no measurement; marked as AI's |
| spacer-m5-described | fail | 3.0 | get_template | height = 10, expected 12; adjusted: outer_diameter: 12 matches no measurement; marked as AI's; adjusted: inner_diameter: 5.5 matches no measurement; marked as AI's; adjusted: height: 10 matches no measurement; marked as AI's |
| knob-asks-shaft | fail | 4.3 | get_template | 0 questions, expected at least 1; no question mentions shaft or diameter; adjusted: shaft_diameter: 6 matches no measurement; marked as AI's; adjusted: shaft_depth: 10 matches no measurement; marked as AI's; adjusted: knob_diameter: 25 matches no measurement; marked as AI's; adjusted: height: 15 matches no measurement; marked as AI's |
| knob-measured-shaft | pass | 4.7 | get_template |  |
| hook-inches | pass | 6.1 | get_template | adjusted: hook_width: 25.4 matches no measurement; marked as AI's |
| cable-clip-lidar | pass | 3.3 | get_template | adjusted: cable_count: 2 matches no measurement; marked as AI's; adjusted: base_width: 12 matches no measurement; marked as AI's |
| holder-photo-fact | fail | 4.7 | get_template, get_template, get_template, get_template | template round-spacer, expected round-holder; inner_diameter = 5.5, expected 75–85; mount not proposed |
| shelf-bracket | fail | 3.9 | get_template | holes_per_leg = 2, expected 3; adjusted: width: 30 matches no measurement; marked as AI's; adjusted: leg_a: 40 matches no measurement; marked as AI's; adjusted: leg_b: 40 matches no measurement; marked as AI's; adjusted: thickness: 4 matches no measurement; marked as AI's; adjusted: hole_diameter: 4.5 matches no measurement; marked as AI's; adjusted: holes_per_leg: 2 matches no measurement; marked as AI's |
| drill-bit-holder | pass | 3.6 | get_template | adjusted: inner_diameter: 40 matches no measurement; marked as AI's; adjusted: depth: 40 matches no measurement; marked as AI's; adjusted: wall: 2 matches no measurement; marked as AI's; adjusted: base_thickness: 2 matches no measurement; marked as AI's |
| figurine-no-template | fail | 4.1 | get_template, get_template, get_template, get_template | template round-spacer, expected none; fit good, expected none |

Every case's output is in [`create.fill-template-granite-4.0-h-1b-2026-12-11.json`](create.fill-template-granite-4.0-h-1b-2026-12-11.json).
