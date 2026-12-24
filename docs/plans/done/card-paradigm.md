# Plan: one Card, styled the native way

**Status:** Superseded: Alex chose Apple's two containers (2026-12-15), forge `docs/plans/ui-overhaul/phase-0/conventions.md` · **Updated:** 2026-12-15 · **Part of:** forge D-63 (kit first) and forge's polish pass ([Phase 0](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/00-phase-0.md)); started from the Gallery's Browse grid work ([h3ckman/forge-ios#234](https://github.com/h3ckman/forge-ios/issues/234), PR [h3ckman/forge-ios#239](https://github.com/h3ckman/forge-ios/pull/239))

**Outcome:** not built as planned. Cards became a look on `GroupBox` and on `NavigationLink`/`Button` (`.groupBoxStyle(.card)`, `.buttonStyle(.card)`), with the edge and size in the environment, rather than a `Card` container with a `CardStyle` (forge decisions C1 and D1, session 0c-2, [h3ckman/forge-ios#246](https://github.com/h3ckman/forge-ios/issues/246)); see [`components.md`](../../ui/components.md#cards-ui-50-and-ui-33).

**Goal:** every card in our apps is a `Card`, a container that holds content and optional art and draws nothing itself, and its look comes from a `CardStyle`, the way a `Button`'s comes from a `ButtonStyle`. A page sets the style once; every card kind on it follows. The same names carry to Android and the web.

**Why:**
- The Gallery's Browse grid needs a Card Style (none, border, shadow, both) and a page Background (plain, grouped, tinted), and Alex asked (2026-12-15) that it be built "the right way": as Apple would, as a paradigm the apps build on.
- ForgeUI already has a card system, half built: `cardSurface()`, `CardSize`, `CardState`, `pinnedMark`, selection, `ArtCardLayout`, and eleven kinds that each draw their own surface (`ModelCard`, `PrinterCard`, `EditorialCard`, `MediaCard`, `StatCard`, `ActionCard`, `RowsCard`, `SummaryCard`, `IntroCard`, `PreviewCard`, plus `GlassCard`). A page can't restyle them together, and each new look means editing every kind.
- The Browse work first added a `PreviewCardLook` environment value and an `edgeToEdge:` parameter to `PreviewCard`. They work, but they aren't how SwiftUI offers variants, so they stay uncommitted and this plan replaces them.

## 1. Apple's paradigm (research, 2026-12-15)

| Source | What it shows |
|---|---|
| [Creating a card view](https://developer.apple.com/tutorials/app-dev-training/creating-a-card-view) (Scrumdinger; finished project read in full) | A card is a plain `struct CardView: View` composed of native views (`VStack`, `Text` in `.headline`, `Label`s in `.caption`), with accessibility labels. **It draws no card chrome**: the preview adds `.background(theme.mainColor)` and, in the next tutorial, the `List` row adds it with `.listRowBackground`. The tutorial's one extension is a style on a native protocol: `TrailingIconLabelStyle: LabelStyle`, exposed as `.labelStyle(.trailingIcon)` through `extension LabelStyle where Self == TrailingIconLabelStyle`. |
| [Adopting collection views](https://developer.apple.com/tutorials/app-dev-training/adopting-collection-views) (Today, UIKit) | A cell keeps three things apart: `contentConfiguration` (what it shows), `backgroundConfiguration` (its color, gradient, corner radius) and `configurationState` (selected, highlighted, dragged). The background starts from a system preset that matches its container, `UIBackgroundConfiguration.listPlainCell()` or `.listGroupedCell()`, and the app changes single values (`cornerRadius = 8`). |
| [`LabelStyle`](https://developer.apple.com/documentation/swiftui/labelstyle), [`GroupBoxStyle`](https://developer.apple.com/documentation/swiftui/groupboxstyle), [`ButtonStyle`](https://developer.apple.com/documentation/swiftui/buttonstyle) | A native component's look is a protocol with `makeBody(configuration:)`; the configuration hands over the parts (a label's title and icon, a group box's label and content); built-in styles are static members; a page sets one with a modifier that reaches every instance inside. |
| [`buttonBorderShape(_:)`](https://developer.apple.com/documentation/swiftui/view/buttonbordershape(_:)), [`controlSize(_:)`](https://developer.apple.com/documentation/swiftui/view/controlsize(_:)) | Independent choices are separate environment modifiers that every style reads, so they combine instead of multiplying styles. |
| [`backgroundStyle(_:)`](https://developer.apple.com/documentation/swiftui/view/backgroundstyle(_:)), [`EnvironmentValues.backgroundStyle`](https://developer.apple.com/documentation/swiftui/environmentvalues/backgroundstyle), [`background(in:fillStyle:)`](https://developer.apple.com/documentation/swiftui/view/background(in:fillstyle:)) | SwiftUI's own way for a container to set the surface its children fill with. `EnvironmentValues.backgroundStyle` is optional (`AnyShapeStyle?`, checked in the iOS 27.2 SDK), so a card can tell "the page set my surface" from "use the default". |
| [`UIBackgroundConfiguration`](https://developer.apple.com/documentation/uikit/uibackgroundconfiguration) | The UIKit counterpart of a card's chrome: fill, corner radius, stroke color and width, visual effect. |
| [HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials) | "Don't use Liquid Glass in the content layer"; Liquid Glass is the layer for controls and navigation. Standard materials (ultra-thin to thick) *are* for the content layer. Our ui-rules rule 33 follows the first half and is stricter than the second (see open questions). |
| [Material 3: Cards](https://m3.material.io/components/cards/overview) | Android has the same three treatments: filled, elevated, outlined. They map onto our edges none, shadow and border, so forge-android gets the same names. |

**What we take:** a card is content; its chrome is a style; independent options are environment modifiers; the surface follows the container. That is the UIKit cell model (content, background, state) said in SwiftUI's words.

## 2. The design

### `Card`: the container
```swift
Card {
    CardText(title: model.name, summary: model.author)   // title, one line, with the size's line limits
    CardMarks(marks)
} art: {
    ModelPreview(model)
}
```
- `Card(content:)` and `Card(content:art:)`. Art is optional (stat, action and rows cards have none).
- It draws nothing itself; it hands its parts to the current `CardStyle`, as `GroupBox` does.
- Accessibility: the card combines into one element by default, its title a header.

### `CardStyle`: the chrome
```swift
public protocol CardStyle {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
    typealias Configuration = CardStyleConfiguration   // .art (optional), .content, .size, .state
}
public extension View { func cardStyle(_ style: some CardStyle) -> some View }
```
Built-in styles, as static members:

| Style | Look | Replaces |
|---|---|---|
| `.inset` (automatic) | Art inset, corners concentric to the card's; words below | Today's `cardSurface()` and `PreviewCard` |
| `.edgeToEdge` | Art to the card's top and sides, clipped by its corners | The Browse grid's Edge to Edge |
| `.overlay` | Words on a scrim over full-bleed art | `CardSize.fullBleed`'s special case in `ArtCardLayout` |
| `.plain` | No chrome: content and art only, for a card inside a `List` row or another container that draws its own background (the Scrumdinger pattern; `.buttonStyle(.plain)` is the precedent) | Ad hoc row cards |

### Options every style reads (environment modifiers)
- `.cardEdge(_:)`: `.none`, `.border` (a hairline in the system separator color, which follows Increase Contrast), `.shadow` (soft; invisible on black in Dark), `.borderAndShadow`. Alex's pick (2026-12-15): a separate modifier, not more styles.
- `.cardSize(_:)`: the existing `CardSize` (compact, regular, large, wide), like `controlSize`.
- `.cardState(_:)`: the existing `CardState` (loading, selected, disabled, error, offline), read by the style instead of wrapping the card.
- The surface: the page sets `.backgroundStyle(...)` (native); a card fills with it, or with the grouped surface when nothing is set. A plain page sets the plain surface (`secondarySystemBackground`); a grouped page needs nothing.

### Card kinds become content
`ModelCard`, `PrinterCard`, `EditorialCard`, `MediaCard`, `StatCard`, `ActionCard`, `RowsCard`, `SummaryCard` and `IntroCard` keep their domain meaning (a model's fit and license, a printer's state) but build on `Card` and stop drawing a surface. `PreviewCard` is removed (Alex's pick): the Gallery's `EntryCard` is a `Card` whose art is the entry's picture; `ScaledPreview` stays. `cardSurface()` lives on only inside the built-in styles, then goes. `GlassCard` stays its own piece until the open question on materials is settled.

## 3. Across the apps
- **Gallery:** Browse's View menu gets Appearance › Card Style (the edges) and Background (Plain, Grouped, Tinted), defaults Plain and Border; Thumbnails › Edge to Edge picks `.edgeToEdge`. A kit entry `kit.card` with a variant per style and per edge, its states, and snapshots (D-63).
- **Thingforge Library:** model grids get the same View menu (zoom, Thumbnails, Card Style, Background), because it's the same paradigm.
- **Discover:** stories on `.overlay`, model shelves on `.edgeToEdge`.
- **Printer dashboard** (a grouped page): `PrinterCard`, `StatCard`, `RowsCard` on `.inset`; `.cardState(.offline)` dims and labels them alike.
- **Create:** `ActionCard`, `SummaryCard`.
- **Android (forge-android):** Compose's `Card`, `ElevatedCard` and `OutlinedCard` (filled, elevated, outlined) for our none, shadow and border edges; the same style names.
- **Design docs (forge `design/components`):** one card spec with styles and edges, instead of a spec per kind.

## 4. Decisions so far (Alex, 2026-12-15)
1. Build the native way: `Card` plus `CardStyle`, not a look passed through a custom environment value.
2. Edges are a separate modifier (`.cardEdge`), not more styles.
3. `PreviewCard` is removed rather than kept as a wrapper.
4. The coordinator phases the work and decides who builds which piece.

## 5. Open questions
1. **Rule 33 and standard materials.** Rule 33 says content, cards included, is solid. The HIG forbids Liquid Glass in the content layer but recommends standard materials there. Should there be a `.material` card style for cards over media (a camera feed, a photo), and does `GlassCard` become it? Recommendation: yes, a `.material` style, using `.regularMaterial`, for cards over media only; rule 33 gains that sentence.
2. **Tinted background.** The Gallery's third background is a wash of the app's tint fading in from the top. Keep it Gallery-only, or a kit page background the apps may use? Recommendation: Gallery-only until a Thingforge screen wants it.
3. **`CardSize.fullBleed`.** It becomes the `.overlay` style; does `CardSize` keep the case for its art aspect? Recommendation: drop it; `.overlay` sets its own aspect.
4. **Android parity.** Name the edges the same on Android (`border`, `shadow`) or use Material's (`outlined`, `elevated`)? Recommendation: our names in shared docs, mapped to Material's in forge-android.

## 6. Work pieces (unphased; the coordinator orders them)
- **Kit:** `Card`, `CardStyleConfiguration`, `CardStyle` and the four built-in styles, `.cardEdge`, `.cardSize` and `.cardState` read from the environment, the surface from `backgroundStyle`; previews at every layout class; `docs/components.md` and `docs/ui-rules.md` (rule 33, and a rule for cards).
- **Gallery kit entry:** `kit.card` with variants per style and edge, states, snapshots; retire `kit.preview-card`.
- **Browse:** `EntryCard` on `Card`; the View menu's Appearance section (Card Style, Background) and Edge to Edge driving the style. The uncommitted Browse work in the worktree `gallery-browse-grid-8882d1` (menu, settings, backgrounds) carries over; its `PreviewCardLook` is dropped.
- **Kinds:** each of the nine kinds moved onto `Card`, one at a time, with its Gallery entry and snapshots; then `PreviewCard` and `cardSurface()` removed.
- **App:** Library, Discover, the Printer dashboard and Create set their page's style and background.
- **Cross-repo:** a forge decision recording the paradigm and the Material mapping; forge `design/components` card spec; a forge-android note.

## 7. How we'll know it's done
- Every card in ForgeUI and the apps is a `Card`; no kind draws its own surface.
- Changing `.cardStyle` or `.cardEdge` on a page restyles every card on it, kinds included, in a snapshot.
- The `kit.card` entry shows every style and edge, in Light, Dark, Increased Contrast and AX5, on plain and grouped pages.
- Browse's Card Style and Background menus drive it, and their choices are remembered.
