# Buttons, empty states and tips: audit, 2026-12-13

_Frozen report. Issue: [h3ckman/forge-ios#221](https://github.com/h3ckman/forge-ios/issues/221) (follows the HIG pass, [#179](https://github.com/h3ckman/forge-ios/issues/179)). The rule it led to: forge `design/components/buttons.md`, `empty-state.md`, `tips.md` ([h3ckman/forge#121](https://github.com/h3ckman/forge/issues/121))._

**Why:** on his iPhone, Alex found buttons in three or four sizes and the sign-in tip in two looks: "Can we customize size but still follow Apple's guidelines and be relatively/completely native? I'd probably like sizing somewhere between the two" (the Library and Printer empty states).

## What the platform offers
Measured on the iPhone 18 Pro Max simulator, iOS 27.2, default text size ([`button-sizes.png`](2026-12-13-buttons-and-tips/button-sizes.png)):

| Button | Height |
|---|---|
| `.borderedProminent` inside `ContentUnavailableView`, no size set | 28 pt: the view draws its actions small |
| the same, `.controlSize(.regular)` | 34 pt |
| the same, `.controlSize(.large)` or `.extraLarge` | 50 pt |
| a plain button in `ContentUnavailableView` | a line of body text |

So Printer's empty state (no size set) drew 28 pt and Library's (`.large`) 50 pt. There is no native size between them except regular, 34 pt, and it only applies inside an empty state when set on the button itself.

## What the app had (main at 7992809)
**Sizes:**
- `.controlSize(.large)`: Library's empty state (`Projects/ProjectsView.swift:532`, three buttons in three styles), a model's page (`Discover/CatalogItemView.swift:178`, `:195`), a project's Slice (`Projects/ProjectDetailView.swift:186`), Make It and Save (`Create/TypingPage.swift:174`), the scan review (`Create/ScanReviewView.swift:92`, `:153`, `:166`).
- Default size inside an empty state, so small: Printer (`Printer/PrinterView.swift:361`), Library's read error (`Projects/ProjectsView.swift:141`), the empty plate (`Workspace/WorkspaceView.swift:241`), a failed model build (`Create/ScanModelView.swift:89`).
- Regular, by default: the Printer tab's cards (`Printer/PrinterView.swift:113`, `:120`, `:180`–`:187`, `:385`–`:409`, `:504`), the printer doctor (`Printer/Doctor/HealthCards.swift:47`, `:50`, `:86`; `LogViewer.swift:176`), the slice inspector (`Workspace/SliceInspector.swift:86`–`:133`), kept plates' Open (`Workspace/KeptPlateViews.swift:161`), Library's Get Info (`Projects/LibraryInfoView.swift:45`), Create's goals and typing page (`Create/CreateGoals.swift:282`, `:286`; `TypingPage.swift:141`, `:280`, `:285`), the frame recorder (`System/FrameRecorderView.swift:53`–`:72`).
- `.controlSize(.small)`: Print Again (`Projects/ProjectDetailView.swift:247`), Search's per-site Sign In, prominent (`Search/SearchBrowseView.swift:77`), Create's choice chips (`Create/CaptureDetails.swift:125`, `:371`).
- Liquid Glass over the camera: Create (`Create/CreateView.swift:577`, `:613`), Object Capture (`Create/ObjectCaptureFlow.swift:68`, `:178`). Walkthrough sheets: large, full width (`ForgeUI/AppGuides/WalkthroughSheet.swift`).

**Empty states:** 20 `ContentUnavailableView`s. With actions: Library (filled, bordered and text, all large), Printer (filled and text links), the plate (filled and a text button), the scan failure (filled or text, then text), the AI suggestion (a text button alone), Library's read error (filled).

**Tips:** one style for guides tips (`ForgeUI/AppGuides/CompactTipViewStyle.swift`: small text links, a plain ✕), and one other: Discover's sign-in card, its own `SiteSignInTip` drawn by `Discover/InlineActionTipStyle.swift` with a bordered Sign In and a filled ✕ circle. Search showed the same invitation as the guides tip `discover.signIn` (`Search/SearchBrowseView.swift:25`), worded differently and closed separately.

## What changed
- **The size:** Alex compared the pictures and chose Printer's (2026-12-13): "I like the Printers default more, use that." That is `ContentUnavailableView`'s default, `.controlSize(.small)`, 28 pt, now set on every bordered button so pages match empty states. The first proposal, regular (34 pt) for all, is in the first pictures below.
- `actionButton(_:)` in ForgeUI (`Components/ActionButton.swift`): `.primary` (`.borderedProminent`) and `.secondary` (`.bordered`), both small. Every bordered button in `App/Sources` and ForgeUI's guides overlay now uses it; walkthrough sheets, Liquid Glass camera controls and toolbars keep the system styles, as `buttons.md` lists.
- Empty states: one primary button, others plain, so the system draws them as text. Library now looks like Printer.
- Every page action is the same size: those that were large (Open in Workspace, Slice, Make It, the scan review) and those that were regular (the Printer tab's cards, the slice inspector, the printer doctor) are small, like Print Again. Kept plates' Open and Search's site Sign In are bordered rather than filled.
- The sign-in card is the guides tip `discover.signIn` on both Discover and Search, in the one tip style; it shows on three visits (was: once on Search, until closed on Discover). `SiteSignInTip` and `InlineActionTipStyle` are gone.

Before and after: [`empty-states-before-after.png`](2026-12-13-buttons-and-tips/empty-states-before-after.png) (Library before, the 34 pt proposal; Printer before, the 34 pt proposal), [`small-before-after.png`](2026-12-13-buttons-and-tips/small-before-after.png) (as merged: Library before, after; a project page before, after), [`sign-in-before-after.png`](2026-12-13-buttons-and-tips/sign-in-before-after.png) (Discover before, after; Search after, which already used this style in the app).

**Left as found:** in light mode the tip card's surface colour is close to Discover's white background, for every tip there (not only sign-in).
