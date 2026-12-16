# Mockups, round 1: Create, Discover and Library ([h3ckman/forge-ios#119](https://github.com/h3ckman/forge-ios/issues/119))

_Status: reviewed, round 2 asked for, 2026-12-12. Brief: [`plans/navigation-rework-mockups.md`](../plans/done/navigation-rework-mockups.md); plan: [`plans/navigation-rework.md`](../plans/done/navigation-rework.md)._

The first batch from the design model: Flows 5, 10 and 2 (35 frames, iPhone and iPad). Alex: "not quite what I want yet", and he doesn't like Search sitting apart from the tab bar. The frames are kept here as contact sheets of the PDFs; the HTML export of the same round is imported as plain HTML in [`mockups/navigation-rework/round-1/`](../mockups/navigation-rework/README.md). Below are the review and the asks for round 2; the "Round 2" list at the end is written to be handed straight back to the design model.

## What came back

| Sheet | Frames |
|---|---|
| ![Create 1](2026-12-12-mockups-round-1/create-a.jpg) | Create, aiming in Part: depth mesh, object box, "Use these sizes"; ember and blue tints |
| ![Create 2](2026-12-12-mockups-round-1/create-b.jpg) | Three goals (Measure · Part · Scan); typing over the camera with prompt chips; measuring; full screen |
| ![Create 3](2026-12-12-mockups-round-1/create-c.jpg) | Scan with Macro, coverage ring and tap-to-focus; a hint; the panel as a sheet |
| ![Create 4](2026-12-12-mockups-round-1/create-d.jpg) | iPad with the panel as a column; a phone on its side |
| ![Discover 1](2026-12-12-mockups-round-1/discover-a.jpg) | Discover home, varied; rows per site; dark; the sign-in card |
| ![Discover 2](2026-12-12-mockups-round-1/discover-b.jpg) | Model page, actions first; formatted About, Files, Links; dark; rendering on the device |
| ![Discover 3](2026-12-12-mockups-round-1/discover-c.jpg) | iPad home and model page |
| ![Library 1](2026-12-12-mockups-round-1/library-a.jpg) | Library home with Continue and Recent; blue tint; dark; the ＋ menu |
| ![Library 2](2026-12-12-mockups-round-1/library-b.jpg) | Title menu (save location); "Save new projects in…?"; a project page; empty Library; the first-save note |
| ![Library 3](2026-12-12-mockups-round-1/library-c.jpg) | iPad with the sidebar: Library's sections, Folders, printers, Settings |

## What works (keep it)
- **Create:** the describe field over the camera with its microphone; *PART · SCAN* as plain text like the Camera app; the measuring state (reticle, "Now the other end", one *Done*); full screen; the Macro badge, coverage ring and tap-to-focus square in Scan; the panel with the description first and the source badges (measured, LiDAR ±8, AI-inferred).
- **Discover:** a varied hero; short rows per site; the sign-in card; the model page with actions right under the title; "Rendering a preview on this iPhone…" and the "Rendered on this iPhone" tag; the iPad two-column model page.
- **Library:** the title menu for where new projects save; the *Save Here / Only Show Its Projects* question; *Continue*; a grid with real thumbnails; the project page led by **Slice** with *Prints* and *Print Again*; the empty Library; "Saved to iCloud Drive › Thingforge"; the iPad sidebar with Folders and printers.

## What to change
**Everywhere**
1. **Search sits apart from the tab bar (Alex).** That's how iOS 26/27 draws `Tab(role: .search)` on iPhone: a separate circle at the end. Draw Search as an **ordinary fifth tab inside the bar** (magnifier, label "Search"). Its page has the search field at the top, always visible, and the Browse content (categories, sources, your library, printer, help) under it. This also matches Android's five equal destinations, and the iPad sidebar mockup already lists Search as a row. Trade-off noted in the plan, §6.
2. **The model art.** The hook-with-an-arrow shape appears on almost every card and reads as an icon (a "return" arrow), not a printed part. Use believable renders of varied printable parts: a bracket, a clip, a knob, a box with a lid, a planter, a gear.
3. **Tint:** settle on ember for round 2 (the blue variants did their job); one ember variant per flow is enough.
4. **The current-print accessory** shows in one Library frame only. Show it consistently above the tab bar, full width, on every tab while something prints.

**Create**
5. **The depth mesh** is a flat floor grid behind the object. It should hug the surfaces that have been seen (the desk *and* the part), fade with distance, and make "seen" and "not seen yet" look different. That's what tells the person it's scanning.
6. **The object box.** In the PDFs it shows as a hexagonal icon over an empty slot; the HTML export (imported later, `docs/mockups/navigation-rework/round-1/`) shows the outline does trace the object in the photo. Keep that, and align the 3D box with the object too, with corner dots.
7. **"Use these sizes"** floats mid-frame as an orange primary button, competing with the shutter. Anchor the size line under the box, smaller, with *Use* as a secondary (glass) button; the shutter stays the only primary.
8. **The top bar:** the keyboard icon on its own is cryptic; label it *Type* (it switches to the typing page). The "42 cm" pill looks like a measurement of the part; show the distance small, inside the hint area, and only when it matters (too close or too far).
9. **Save appears twice** (top bar and panel). Keep the top bar's *Save*; the panel closes with *Done*.
10. **Typing over the camera:** the orange send arrow implies sending to an AI. The keyboard's Return says *Done*; drop the arrow, or make it a plain checkmark.
11. **Measuring:** add *Undo* for the last point.
12. **A phone on its side:** the field at the bottom left collides with the tab bar. In compact height hide the tab bar while the camera is up, or lift the field to the top left.
13. **The panel:** "Answer a Few Questions" in sentence case: "Answer a few questions". The title "Capture" with ✕ and Save duplicates the camera's chrome: title it with the description, *Done* only.
14. **Still missing:** the typing page (Flow 4), Scan's *Walk around* (Object Capture), Camera Control's overlay (Flow 9).

**Discover**
15. **Cards lost their licence and fit lines** (today's app has them). Keep a small licence mark and a "fits" check under the source.
16. **Three ways out to the site** on the model page (*MyMiniFactory ↗*, *Links › Open on MyMiniFactory*, *The creator's page*). Keep the button and the creator link; drop the duplicate.
17. **Open on the Plate with three files:** say what it opens: all three, or a short chooser ("Which size?"). Label the per-file plate button in *Files*.
18. **Browse by Category** should open Search's Browse page, not a page of Discover's own.

**Library**
19. **"Sort" as orange text** beside *Recent* reads as a link. Put sort and view (grid or list, group by project) in a toolbar menu.
20. **The iPad Continue card** is half-width and lonely. Make it a full-width row, or a card in the grid.
21. **A project page** could show which folder it's in (small, under the title) when there's more than one folder.

## Round 2: asks for the design model
In order: (1) Search as a fifth tab inside the bar, with its Browse page (Flow 3), iPhone and iPad. (2) Create with items 5–14, and the typing page (Flow 4). (3) Discover with 15–18. (4) Library with 19–21. Ember only, light and dark only where the brief asks. Use believable part renders (item 2). Keep every "What works" item as it is.
