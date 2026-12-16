# Mockup brief: Thingforge's tabs, Library, Search and Create ([h3ckman/forge-ios#119](https://github.com/h3ckman/forge-ios/issues/119))

**Status:** done (2026-12-16) · **Updated:** 2026-12-16

**Outcome:** Finished: rounds 1–3 were made from this brief and reviewed, and round 3 is the reference ([`mockups/navigation-rework/`](../../mockups/navigation-rework/README.md)).

This brief is written to be handed, with the screenshots and the plan, to a designer or a model that knows nothing about the project. In the zip it travels in, the plan is `PLAN.md`, this file is `BRIEF.md`, and the screenshots are in `screens/` (the same images are in this repo's `docs/reports/2026-12-12-navigation-audit/`).

## 1. What Thingforge is
An iPhone and iPad app for 3D printing, made by one developer (Alex) and meant to be sold later. The whole loop happens on the device:
1. **Find** a model someone else made (a catalogue: NASA's public-domain models, MyMiniFactory, Thingiverse, simple shapes Thingforge makes itself), or
2. **Create** one: point the camera at a real object, describe what you need ("a hook for a 20 mm rail"), measure it with the iPhone's LiDAR depth sensor or type caliper numbers, or scan it from photos into a 3D model;
3. **Slice** it on the phone (turn the 3D model into printer instructions, "G-code") on **the plate**, a 3D view of the printer's bed;
4. **Print** it: send it to a printer on the home network (Klipper/Moonraker or OctoPrint), or export the file;
5. **Keep a record**: every model, slice and print is saved as plain files in a folder (iCloud Drive by default).

**Principles to respect in every mockup:**
- **Use as much or as little as you want:** every tab works alone. No printer, no folder, no account and no AI is ever required. Setup happens only when a feature first needs it, and every step can be skipped.
- **Private and on the device:** nothing leaves the device unless the person chooses. AI is optional (on-device by default; the person's own Claude account as an opt-in), and every value AI produced carries a small **AI** mark.
- **Accuracy you can see:** every dimension shows where its number came from and how sure it is: "42.0 mm, measured" (green), "41 mm, LiDAR ±8 mm" (blue), "AI-inferred" (purple).
- **Plain names, Apple's standard controls.** Tab bars, sidebars, lists, sheets, toolbars, menus, segmented controls, search fields, as iOS 26/27 draws them (Liquid Glass). No custom pills or strips where a system control exists. SF Symbols for icons. Custom drawing only on the camera and the 3D canvas.
- **iPhone and iPad designed together:** every screen has a phone layout and a wide layout, chosen by window width, not device.

## 2. Glossary
| Word | Means |
|---|---|
| Model | a 3D file: STL, 3MF or OBJ |
| G-code | the printer's instructions, made by slicing |
| Slice / slicing | turning a model into G-code with print settings (layer height, infill…) |
| The plate | the 3D view of the printer's bed where models are placed, sliced and previewed (called "Workspace" in today's app; being renamed) |
| Project | a folder holding a model, its versions, slices, print records and captures |
| Library | the new name for the Projects tab |
| Capture | what Create gathers about a real object: description, photos, measurements, a scan |
| LiDAR | the iPhone Pro's depth sensor: distance to every point in view, ±1 cm or so |
| Object Capture | Apple's guided walk-around: you circle an object while it takes photos, then it builds a 3D model |
| Point cloud | the 3D dots of everything a scan has seen so far |
| Preflight | the safety check before a print starts remotely |
| Demo mode | sample projects and a simulated printer (all the "demo" screenshots use it) |

## 3. Sizes, type and colour
- **iPhone:** 440 × 956 pt (iPhone 18 Pro Max; screenshots are 1320 × 2868 px at 3×). Also check 402 pt wide (smaller Pro) and a phone on its side.
- **iPad:** 1024 × 1366 pt portrait (iPad Air 13"; screenshots 2048 × 2732 px at 2×). Layout classes by window width: compact < 600 pt, medium 600–839, expanded 840–1199, large ≥ 1200.
- **Type:** SF Pro, Apple's text styles (Large Title, Headline, Body, Footnote…), Dynamic Type.
- **Colour:** system backgrounds and labels, light and dark. Brand: **ember** `#E0531B` (light) / `#FF6A2E` (dark) as the accent (from `brand/color.tokens.json`, which the app reads; `color-roles.md` is an older proposal, and where the two disagree the tokens win), **bronze** `#B8693C`, **steel** `#55657A`; printer states: printing `#1C66D9`, heating `#A86000`, paused `#7550D1`, done `#1B7F37`, error `#CC2B2B`. Today's app uses system blue as its tint except in the welcome; **show both ember and blue tints** for at least Library and Create so Alex can choose. The app icon is `brand/AppIcon-1024.png` (a layered anvil with a spark).
- **Create is always dark** (a camera reads best with dark chrome); every other tab follows the system appearance.

## 4. Today's screens (in `screens/`)
| File | What it shows |
|---|---|
| `iphone-discover.png`, `ipad-discover.png` | Discover: story cards, then rows of catalogue models with licence and "fits your printer" |
| `iphone-model-page.png` | A catalogue model: picture, author, *Open in Workspace*, *Add to Projects*, fit, licence |
| `iphone-plate-prepare.png` | The plate: the model on the printer's bed, move/rotate/scale tools, *Slice* in a bottom sheet |
| `iphone-create-hybrid.png`, `-measure`, `-scan`, `-describe`, `-custom` | Create in each of its five modes (no camera in the simulator, so a placeholder; on a phone the live camera fills the screen) |
| `iphone-hybrid-panel.png`, `iphone-scan-panel.png`, `ipad-create-hybrid.png` | Create's panel: the mode's section, description, AI level, dimensions, photos, Save |
| `iphone-hybrid-typing.png`, `ipad-hybrid-typing.png` | Typing a description: rows above the field change as you type; on iPad the keyboard pushes the camera controls up (the bug being fixed) |
| `iphone-describe-chat.png` | Describe's guided questions as a chat |
| `iphone-type-measurement-sheet.png` | Typing a measurement |
| `iphone-projects.png`, `ipad-projects.png`, `iphone-project-detail.png` | Projects today: a plain list, then a file list with raw folder names |
| `iphone-projects-empty-fresh.png` | Projects on a fresh install: only *Choose Folder…* |
| `iphone-printer.png`, `ipad-printer.png`, `iphone-printer-empty-fresh.png` | Printer: status, health, temperatures; and with no printer (export only) |
| `iphone-search.png` | Search before typing: help topics only |
| `iphone-settings.png`, `iphone-settings-2.png` | Settings |
| `iphone-welcome-1.png` … `-4-done.png` | First-launch welcome: intro, AI, *Where projects live*, tips, summary |
| `ipad-sidebar.png` | iPad's sidebar: just the five tabs |

## 5. What to mock up
For each flow: **iPhone (compact) and iPad (expanded or large)**, the key states listed, light and dark where the screen isn't always dark. Annotate what each control does and which system component it is. Where the brief offers alternatives, draw them side by side.

### Flow 1: The tab bar and the sidebar
Tabs: **Discover · Create · Library · Printer · Search**, five equal tabs **inside one bar**. Search is an ordinary tab, not the system's separate search circle (Alex, after round 1). Settings from a gear in each tab's toolbar.
- iPhone: the floating tab bar, with the **current-print accessory** above it (a small bar: "● Printing tower.gcode · 42 % · 31 min"; tap → Printer).
- iPad: the sidebar showing Library's sections (Continue, Models, Prints, Captures, Folders) and the printers under Printer; Settings at the bottom of the sidebar.

### Flow 2: Library, and where things are saved
States:
1. **Library with content:** title *Library ▾*; a search field; a segmented filter *All · Models · Prints · Captures*; *Continue* (an unsaved plate, "2 objects · 5 min ago"); a grid of things with thumbnails, name and one line ("1 model · printed 3 h 12 m"); a ＋ menu (*New Plate*, *Import a File*, *Add a Folder…*).
2. **The title menu open** (*Save new projects to*: ✓ Thingforge, iCloud Drive · 3d Printing, iCloud Drive · *Add a Folder…* · *Show in Files*).
3. **Adding a folder:** after the system folder picker, an alert: *Save new projects in "3d Printing"?* → *Save Here* / *Only Show Its Projects*.
4. **A project page:** the model big with **Slice**; *Prints* as readable records ("3 h 12 m · 12 g · 0.20 mm · Ender 3 · printed Dec 10") with *Print again*; *Captures*; *Show in Files* at the bottom.
5. **Empty Library on a fresh install:** what Library is, then *Find a Model* (goes to Discover) and *Import a File*, with *Use a folder you already have* as a smaller link; a footnote "New projects save to iCloud Drive › Thingforge".
6. **The first save's note** (from Create or Discover): a small banner or alert "Saved to iCloud Drive › Thingforge. Change where new projects go from Library's title."
7. **iPad:** grid of larger cards, the sidebar with Library's sections and *Folders*.

### Flow 3: Search and Browse
1. **Before typing (Browse):** category tiles (Space, Household, Tools, Toys, Repairs…), *Sources* (Featured, Thingforge Originals, MyMiniFactory "Signed in", Thingiverse "Sign in"), *Your library* (Models, Prints, Captures, Folders), *Printer* (Files, Macros, History), *Help* as a list.
2. **Typing "hook":** results grouped by where they are: *Featured*, *MyMiniFactory*, *Your library*, *Printer files*, *Help*, each with *See All*.
3. **A scoped search inside Library** whose last row is *Search everywhere for "hook"*.
4. Search is a tab inside the bar like the others; its field sits at the top of its page, always visible.

### Flow 4: Create, the typing page (no camera)
For people who only want to type; also what Create shows before the camera has ever been used.
1. **Empty:** large field *What do you want to make?*, starter chips (Hook, Bracket, Box with a lid, Replacement part, Holder, Spacer), a **camera button** in the toolbar, a hint "Or point the camera at the part to measure it".
2. **With a description** ("hook for a 20 mm rail"): *Dimensions that matter* as rows (Rail diameter 20 mm ✓ measured · Hook depth — mm · Wall thickness — mm), each typed in place with the source badge; *Suggest values* with the AI mark (only when AI is on); *Make it* (primary) and *Save*.
3. **After *Suggest values*:** filled rows marked "AI-inferred, Apple's model", each with keep/clear.
4. **iPad:** two columns (description left, dimensions right).

### Flow 5: Create, the camera page
Always dark. The camera fills the screen (use a photo of a desk with a small plastic part, a bracket or a clip, as the camera image).
1. **Aiming, goal Part:** top: *Save* (when there's something to save), a keyboard button (back to the typing page), a full-screen button, the LiDAR distance "42 cm". Over the object: a **faint depth mesh** (thin wireframe triangles on the surfaces already seen) and an **outline and box around the object in focus** with "≈ 64 × 22 × 40 mm · LiDAR ±8" and *Use these sizes*. Bottom: the **describe field** (a real text field over the camera), the goal switcher as plain caps text like the Camera app (*PART · SCAN*, the current one highlighted), and a bar: *Measure* · shutter · *Type a number*. Tab bar visible.
2. **Typing in the field over the camera:** camera dimmed; field above the keyboard; prompt chips above the field (*Hole diameter? · Hook depth?*); nothing else moves.
3. **Measuring:** only a reticle in the middle, "Now the other end", a line from the first point with "38.5 mm ±6", the **+** shutter and *Done*.
4. **Full screen:** no tab bar, navigation bar, status bar or field: the camera, the shutter and live hints only, and a small button to restore.
5. **Goal Scan, photo mode:** shutter = photo, *Photos* (import from the library), *Walk around* (Apple's Object Capture); a small *Macro* badge when the lens switches for close-ups; a coverage ring (eight segments round the object, filled as sides are photographed) and a count "23 photos · enough to try"; tap-to-focus square where the person tapped.
6. **A hint:** one pill at a time at the top ("More light", "Move closer", "Phone is warm: depth may be less accurate").
7. **The panel** (a sheet on iPhone, a column on iPad): Description first, then Dimensions with source badges, Still wanted, Photos, AI level (*Off · Help · Lead*), Save.
8. **iPad:** camera with the panel as a column on the right; the describe field stays over the camera.
9. **A phone on its side:** controls on the trailing edge, field on the leading edge.

### Flow 6: The review before building a model
After a scan (walk-around or photos), before *Make a model* (which takes minutes):
1. A 3D **point cloud** of the object (thousands of small dots, spinnable), or for a photo scan the **camera positions** as small markers on a ring around the object;
2. the **coverage ring** (front, front left, left… top), thin sides highlighted, with prompts "Take 3 more from the back";
3. the **object's box and size** from LiDAR ("≈ 64 × 22 × 40 mm");
4. buttons: **Make a Model** (primary) · **Another Pass** (or *Flip It and Scan the Bottom*) · **Add Photos**.
iPhone and iPad.

### Flow 7: The plate's entry points
1. Library's ＋ menu with *New Plate*; a project's **Slice** button; Discover's model page with **Open on the Plate** (renamed from *Open in Workspace*) and **Add to Library**.
2. Closing a plate with changes: *Keep this plate?* → *Keep* (it appears under *Continue*) / *Discard*.

### Flow 8: First launch
The welcome without the *Where projects live* step: intro → AI (optional) → printer (optional; *Find My Printer* / *Export Only*) → tips → done. Then the first tab with a one-line tip "Each tab works on its own".

### Flow 9: Camera Control (the hardware button on the phone's side)
Two frames: (1) the button's light-press overlay in Scan's photo mode with a picker *Macro · 1× · 2× · 5×* (Apple draws this overlay; show where it appears and what it offers); (2) a note that a click takes the photo, or adds a measuring point while measuring.

### Flow 10: Discover and a catalogue model page
Discover now has two sign-in sources besides NASA's Featured models and Thingforge's own simple shapes: **MyMiniFactory** and **Thingiverse**, each signed in per person.
1. **Discover home, varied:** a hero carousel mixing sources (not all NASA); then short rows of about six with *See All*: Featured, Thingforge Originals, *New on MyMiniFactory*, *Popular on Thingiverse*; the NASA shelf lower down; a *Browse* row that opens Search's Browse page.
2. **No site signed in:** a dismissible card near the top: "See models from MyMiniFactory and Thingiverse" with *Sign In* (opens Settings › Discover › Sources). The same card in Search's Browse page.
3. **A model page, actions first:** a picture gallery (swipe), title, creator ("by …") and source; then **Open on the Plate** (primary), **Add to Library**, *Open on MyMiniFactory*; a compact licence line ("CC BY 4.0 · credit the creator"); fit ("Fits your printer · 127 × 127 × 74 mm"); the description collapsed to about four lines with *More*, formatted (paragraphs, lists, links); files; links.
4. **A model without a picture:** a placeholder while the first small file renders on the device, then the rendered image.
5. **iPad:** gallery on the left, details and actions on the right.
Today's version: `iphone-model-page.png`, `iphone-discover.png`, `ipad-discover.png`.

## 6. Don'ts
- Don't invent features beyond this brief; mark ideas of your own as "idea".
- Don't use custom tab bars, floating pills, or bespoke segmented strips where the system has a control.
- Don't put text on the camera without a material behind it (glass or a dark scrim); keep the camera mostly clear.
- Don't show storage choices before something is saved.
- Don't use the words "workspace", "working directory" or "mode" in the UI.
- No real people's names, logos other than the catalogue sources' own names, or personal network details in mockups.

## 7. Settled for the mockup round (Alex, 2026-12-12)
Answers to the first questions the kit raised:
1. **Colours come from `brand/color.tokens.json`**, not `color-roles.md`. Ember is `#E0531B` light and `#FF6A2E` dark.
2. **Printer states as the tokens have them**: printing blue `#1C66D9`, heating amber `#A86000`, paused purple `#7550D1`, done green, error red. The ember/bronze/grey scheme in `color-roles.md` isn't adopted; don't draw it.
3. **The camera image is a picture slot.** Leave a clearly marked slot over a stylised placeholder (a desk, a small grey bracket, soft light); Alex drops a real photo in to judge the glass and the scrim.
4. **Scope: about 40–50 frames, in batches.**
   - Batch 1: Flows 5, 2 and 10. Batch 2: 4, 3 and 6. Batch 3: 1, 7, 8 and 9.
   - Draw every state on iPhone, and only the main state of each flow on iPad.
   - Create is dark only. Draw Library's and Discover's first screens in both light and dark; everything else in light.
   - Draw tint alternatives (ember and blue) only for Library's first screen and Create while aiming.
5. **One canvas page per flow is fine**; no separate HTML files are needed. Export each page as an image at the end of each batch, so they can be linked from the plan.

## 8. Round 2 (after the round-1 review)
Round 1 (Flows 5, 10 and 2) is reviewed in `REVIEW-ROUND-1.md` in the kit (in the repo: [`reports/2026-12-12-mockups-round-1.md`](../../reports/2026-12-12-mockups-round-1.md)). Its last section, "Round 2: asks for the design model", is the order of work: Search as a fifth tab inside the bar with its Browse page first, then Create with the typing page, then Discover, then Library. Keep everything under "What works".

## 8a. Round 3: the last round for now
Round 2 (every flow) is reviewed in `REVIEW-ROUND-2.md` in the kit (in the repo: [`reports/2026-12-12-mockups-round-2.md`](../../reports/2026-12-12-mockups-round-2.md)). Alex settled the open choices: **two goals (Part · Scan)**, **Search** as the fifth tab, and the **tab bar kept on Create's camera page with the current-print bar hidden there**. Round 3 makes the eight changes listed at the end of that review and nothing else. **It's the last iteration before the redesign is built**, so the frames it returns become the reference for the code.

## 9. What to hand back
- One file per flow (HTML/CSS or SVG is easiest to review in a browser; images are fine), iPhone and iPad frames side by side, with short annotations.
- A list of the questions the mockups raised.
- Where you chose between alternatives, say which and why.
