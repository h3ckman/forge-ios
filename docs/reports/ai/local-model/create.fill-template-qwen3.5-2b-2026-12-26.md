# AI eval: create.fill-template v1

- Provider: Thingforge on-device model (`Qwen3.5 2B`)
- Date: 2026-12-26T13:04:33Z
- Passed: 9 of 10
- Model file: `Qwen3.5-2B-Q4_K_M.gguf` (1222 MB)
- Runtime: llama.cpp, Metal, context 4096, greedy, grammar-constrained
- Load: 0.3 s; footprint 318 MB after load, peak 446 MB above the process baseline; peak resident 1555 MB (mapped weights included)
- Prompt: 19226 tokens decoded at 4170 tok/s (28028 reused from the context)
- Generation: 1838 tokens at 21.5 tok/s over 27 replies

| Case | Result | Seconds | Tools | Notes |
|---|---|---|---|---|
| box-measured-inside | pass | 6.1 | get_template |  |
| spacer-m5-described | pass | 5.7 | get_template |  |
| knob-asks-shaft | fail | 6.8 | get_template | 0 questions, expected at least 1; no question mentions shaft or diameter |
| knob-measured-shaft | pass | 7.8 | get_template |  |
| hook-inches | pass | 8.3 | get_template |  |
| cable-clip-lidar | pass | 9.8 | get_template |  |
| holder-photo-fact | pass | 14.1 | get_template |  |
| shelf-bracket | pass | 15.7 | get_template |  |
| drill-bit-holder | pass | 8.9 | get_template |  |
| figurine-no-template | pass | 7.0 | get_template |  |

## Outputs

### box-measured-inside

```json
{
  "templateId": "box-with-lid",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "inner_width",
      "number": 60,
      "basis": "measured"
    },
    {
      "name": "inner_depth",
      "number": 40,
      "basis": "measured"
    },
    {
      "name": "inner_height",
      "number": 25,
      "basis": "measured"
    },
    {
      "name": "wall",
      "number": 2,
      "basis": "inferred"
    },
    {
      "name": "lid",
      "option": "sliding",
      "basis": "inferred"
    }
  ],
  "summary": "A box with a sliding lid 60 mm wide, 40 mm deep, and 25 mm high."
}
```

### spacer-m5-described

```json
{
  "templateId": "round-spacer",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "outer_diameter",
      "number": 12,
      "basis": "described"
    },
    {
      "name": "inner_diameter",
      "number": 5.4,
      "basis": "inferred"
    },
    {
      "name": "height",
      "number": 12,
      "basis": "described"
    }
  ],
  "summary": "A round spacer 12 mm tall for an M5 bolt."
}
```

### knob-asks-shaft

```json
{
  "templateId": "knob",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "shaft_diameter",
      "number": 10,
      "basis": "inferred"
    },
    {
      "name": "shaft_shape",
      "option": "d-shaft",
      "basis": "inferred"
    },
    {
      "name": "shaft_depth",
      "number": 15,
      "basis": "inferred"
    },
    {
      "name": "knob_diameter",
      "number": 30,
      "basis": "inferred"
    },
    {
      "name": "height",
      "number": 20,
      "basis": "inferred"
    },
    {
      "name": "grip",
      "option": "smooth",
      "basis": "inferred"
    }
  ],
  "summary": "A replacement knob for a stove shaft."
}
```

### knob-measured-shaft

```json
{
  "templateId": "knob",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "shaft_diameter",
      "number": 6,
      "basis": "measured"
    },
    {
      "name": "shaft_shape",
      "option": "d-shaft",
      "basis": "inferred"
    },
    {
      "name": "shaft_depth",
      "number": 10,
      "basis": "inferred"
    },
    {
      "name": "knob_diameter",
      "number": 30,
      "basis": "inferred"
    },
    {
      "name": "height",
      "number": 20,
      "basis": "inferred"
    },
    {
      "name": "grip",
      "option": "smooth",
      "basis": "inferred"
    }
  ],
  "summary": "A replacement knob for a guitar amp D shaft with a 6 mm shaft diameter."
}
```

### hook-inches

```json
{
  "templateId": "wall-hook",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "hook_width",
      "number": 25.4,
      "basis": "described"
    },
    {
      "name": "reach",
      "number": 40,
      "basis": "inferred"
    },
    {
      "name": "opening",
      "number": 15,
      "basis": "inferred"
    },
    {
      "name": "plate_height",
      "number": 50,
      "basis": "inferred"
    },
    {
      "name": "thickness",
      "number": 4,
      "basis": "inferred"
    },
    {
      "name": "mount",
      "option": "screws",
      "basis": "inferred"
    },
    {
      "name": "screw_diameter",
      "number": 4,
      "basis": "inferred"
    }
  ],
  "summary": "A 25.4 mm wide coat hook that screws to the back of a door."
}
```

### cable-clip-lidar

```json
{
  "templateId": "cable-clip",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "cable_diameter",
      "number": 4.2,
      "basis": "measured"
    },
    {
      "name": "cable_count",
      "number": 2,
      "basis": "inferred"
    },
    {
      "name": "base_width",
      "number": 20,
      "basis": "inferred"
    },
    {
      "name": "mount",
      "option": "screw",
      "basis": "inferred"
    }
  ],
  "summary": "A cable clip for two 4.2 mm charging cables along the desk edge."
}
```

### holder-photo-fact

```json
{
  "templateId": "round-holder",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "inner_diameter",
      "number": 75,
      "basis": "photo"
    },
    {
      "name": "depth",
      "number": 40,
      "basis": "inferred"
    },
    {
      "name": "wall",
      "number": 2,
      "basis": "inferred"
    },
    {
      "name": "base_thickness",
      "number": 2,
      "basis": "inferred"
    },
    {
      "name": "mount",
      "option": "screws",
      "basis": "inferred"
    }
  ],
  "summary": "A round holder 75 mm wide for a spray bottle."
}
```

### shelf-bracket

```json
{
  "templateId": "l-bracket",
  "fit": "good",
  "questions": [],
  "parameters": [
    {
      "name": "width",
      "number": 120,
      "basis": "measured"
    },
    {
      "name": "leg_a",
      "number": 120,
      "basis": "measured"
    },
    {
      "name": "leg_b",
      "number": 120,
      "basis": "measured"
    },
    {
      "name": "thickness",
      "number": 4,
      "basis": "inferred"
    },
    {
      "name": "hole_diameter",
      "number": 4.5,
      "basis": "inferred"
    },
    {
      "name": "holes_per_leg",
      "number": 3,
      "basis": "described"
    },
    {
      "name": "gusset",
      "flag": true,
      "basis": "inferred"
    }
  ],
  "summary": "A right-angle bracket with 120 mm legs for a shelf, holding 3 screw holes per side."
}
```

### drill-bit-holder

```json
{
  "templateId": "none",
  "fit": "none",
  "questions": [],
  "parameters": [],
  "summary": "A box with lid 100 mm wide, 100 mm deep, and 100 mm high, for holding six 1/4-inch hex bits."
}
```

### figurine-no-template

```json
{
  "templateId": "none",
  "fit": "none",
  "questions": [],
  "parameters": [],
  "summary": "A miniature dragon figurine for a D&D table."
}
```
