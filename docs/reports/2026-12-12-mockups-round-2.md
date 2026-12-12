# Mockups, round 2: all flows ([h3ckman/forge-ios#119](https://github.com/h3ckman/forge-ios/issues/119))

_Status: reviewed, 2026-12-12. Frames: [`mockups/navigation-rework/round-2/`](../mockups/navigation-rework/README.md) (67 frames in nine flows, each with the designer's note). Round 1's review: [`2026-12-12-mockups-round-1.md`](2026-12-12-mockups-round-1.md)._

The design model came back with every flow but 9, which it folded into Create: the tab bar, Library, Search, the typing page, the camera page with Camera Control, the review before building, the plate's entry points, first launch, and Discover. This time it handed over plain HTML files (a `frames/`, `assets/` and `flows/` folder), imported with `tools/mockups/import_folder.py`.

## Contact sheets
| Flow | Sheet |
|---|---|
| 1 · Tab bar and sidebar | ![](../mockups/navigation-rework/round-2/renders/01-the-tab-bar-and-the-sidebar.jpg) |
| 2 · Library | ![](../mockups/navigation-rework/round-2/renders/02-library-and-where-things-are-saved.jpg) |
| 3 · Search | ![](../mockups/navigation-rework/round-2/renders/03-search-the-fifth-tab.jpg) |
| 4 · Typing page | ![](../mockups/navigation-rework/round-2/renders/04-create-the-typing-page.jpg) |
| 5 · Camera page, Camera Control | ![](../mockups/navigation-rework/round-2/renders/05-create-the-camera-page-9-camera-control.jpg) |
| 6 · Review before building | ![](../mockups/navigation-rework/round-2/renders/06-the-review-before-building-a-model.jpg) |
| 7 · The plate | ![](../mockups/navigation-rework/round-2/renders/07-the-plate-entry-points-and-keeping-a-pla.jpg) |
| 8 · First launch | ![](../mockups/navigation-rework/round-2/renders/08-first-launch.jpg) |
| 10 · Discover, model page | ![](../mockups/navigation-rework/round-2/renders/10-discover-and-a-model-page.jpg) |

## Round 1's asks
All 21 are addressed. The ones that changed the most:
- **Search is a fifth tab inside the bar** (3.1–3.5), with Browse before typing (categories, sources, your library, printer, help), results grouped by source, and a scoped search in Library ending in *Search everywhere*.
- **Real photos and believable part renders** replace the placeholder hook; the camera page reads as a camera now.
- **Create:** the depth mesh hugs what's been seen; an outline traces the part with a 3D box on the turntable (hidden edges dashed); the size line is small with a glass *Use*; *Type* is labelled; the distance shows only inside a hint; *Undo* while measuring; one *Save*; the panel is titled with the description and closes with *Done*; the tab bar hides on a phone on its side.
- **New flows:** the typing page (4), Walk around (5.10), Camera Control's light press with a *Macro · 1× · 2× · 5×* picker and its click (9.1–9.2), the review with a point cloud or photo positions (6), *Keep this plate?* (7.5), first launch without the folder step (8).
- **Discover:** licence and fit back on cards; one link out to the site; *Open on the Plate* asks *Which size?* with *All Three on One Plate*.
- **Library:** sort and view in a toolbar menu; a full-width *Continue* on iPad; the project's folder under its title.

## What's still off
1. **The current-print bar covers content.** In Library, Discover and a project page it sits over grid titles and *Show in Files*. Scrolling content should pass under it; at rest, the last row should clear it.
2. **The current-print bar where there's no print.** It shows on the first tab straight after a welcome that chose *Export only* (8.6), and over Create's camera, where it adds a fifth row of controls. Hide it on Create's camera page, and only show it while something prints.
3. **Create still stacks a lot at the bottom:** the describe field, *PART · SCAN*, the capture bar, the print bar and the tab bar take nearly half the screen (5.1). With the print bar gone (item 2) it's four rows; consider letting the tab bar minimise while the camera is up (Flow 1.2 already draws the minimised bar).
4. **The minimised tab bar (1.2) shows a separate search circle again.** With Search as an ordinary tab, the minimised bar shows the selected tab and the print bar only.
5. **The mesh is dense on the part itself** (5.1, 5.9). The outline and box already say what's selected; keep the mesh light on the part and clearer on the surroundings and on what hasn't been seen.
6. **"Flip It and Scan the Bottom"** (6.1) is long for a button: "Scan the Bottom".
7. **iPad navigation varies by frame:** the top tab bar in 3.5, 4.4, 5.8 and 10.5, the sidebar in 1.3 and 2.7. Both are the same system control; pick the sidebar shown for Library and the top bar elsewhere, and say so in the notes, or show the same one throughout.

## Decisions for Alex
- **Two goals or three** (5.1 vs the *MEASURE · PART · SCAN* alternative).
- **Search or Browse** as the fifth tab's name (3.1 vs 3.4). The plan recommends *Search*.
- **The tab bar while the camera is up:** always shown, or minimised (item 3).

## Round 3 asks (for the design model)
Items 1–7 above; the decisions above once Alex makes them; then Flow 9 as its own page if it grows; nothing else needs redrawing.
