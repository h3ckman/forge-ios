<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Design

Forge's shared design values, licensed **CC BY 4.0** (forge D-23): anyone can build compatible tools, with credit. The look and behaviour are shared; the code that draws them is native per platform (forge `docs/ui-design.md`, "Design system: unique but unified").

## Tokens (`tokens/`)
Each file holds one family, in the [Design Tokens Community Group format 2025.10](https://www.designtokens.org/tr/2025.10/format/): groups nest, `$type` is inherited from the nearest group, and `"{color.status.success}"` refers to another token.

| File | Group | What |
|---|---|---|
| `layout.tokens.json` | `layout` | Layout classes: where medium, expanded, and large start; compact height |
| `spacing.tokens.json` | `spacing` | The 8-point spacing scale with half steps (2 … 48) |
| `size.tokens.json` | `size` | Hit target, status dot, thumbnail, floating inspector width |
| `radius.tokens.json` | `radius` | Corner radii |
| `color.tokens.json` | `color` | Roles: accent, surfaces, text, status, printer states, canvas |
| `gcode.tokens.json` | `gcode` | G-code feature, travel, gradient, and tool colors (SlicerKit's `GCodePreview` palette) |
| `typography.tokens.json` | `typography` | Type roles mapped to system styles |
| `motion.tokens.json` | `motion` | Durations and easing curves |

Values are in density-independent units: 1 `px` here is 1 pt on Apple, 1 dp on Android, 1 CSS px.

### Forge's extensions
The format has no modes or platform mappings yet, so Forge keeps them in `$extensions`, where tools that don't know them ignore them:

- **`forge.modes`** (colors): the `$value` is the light appearance; `dark`, `lightIncreasedContrast`, and `darkIncreasedContrast` hold the others. All three are required when one is given. A reference (`{color.status.success}`) carries the target's modes. G-code colors have one value for every appearance.
- **`forge.type`** (typography): `apple` names the Dynamic Type style, `material` the Material 3 type-scale role, `tabularNumbers` asks for same-width digits. The `$value` sizes are the defaults, for the web.
- **`forge.platform`**: a platform's own value where it differs (Android's 48 dp hit target).
- **`forge.swift.collection`** (groups): `array` adds `all`, `dictionary` adds `byName` to the generated Swift.

Each file's root `$description` starts with its SPDX line; it isn't a token.

### Changing a value
Edit the JSON, then run, from anywhere in the repo:

```bash
swift run --package-path Packages/ForgeTokens forge-tokens
```

It writes `Packages/ForgeTokens/Sources/ForgeTokens/Tokens.generated.swift` (never edit that by hand). ForgeTokens' tests, run in CI on Linux, fail when the generated file doesn't match the JSON. The generator rejects anything it doesn't understand (unknown types, broken references, a `hex` that disagrees with the components, a missing mode), so a typo never reaches the app. Compose and CSS generators come from the same files when Android and the web start (forge D-29).

Tune numbers on real devices and change them here, not in views.

## Domain icons
Later (forge `docs/platforms.md`, rule 4): nozzle, hotend, bed, spool, layers, and the rest, drawn once as SVG and exported per platform.
