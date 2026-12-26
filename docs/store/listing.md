# App Store listing: text drafts

_Status: draft for Alex's approval, 2026-12-12 ([h3ckman/forge-ios#93](https://github.com/h3ckman/forge-ios/issues/93)); nothing is entered in App Store Connect until Alex approves (forge D-43). Name and subtitle decided in forge D-58. Wording brought to the app as built, 2026-12-22 ([h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415)). Character limits are App Store Connect's; counts are checked by `tools/store/check_listing.py`._

Fields are in the order App Store Connect shows them. Text inside the fences is what gets pasted.

## App information

| Field | Value |
|---|---|
| Name (30) | `Thingforge: Make It Real` |
| Subtitle (30) | `Scan, design, slice and print` |
| Bundle ID | `app.thingforge` |
| SKU | `thingforge-ios` |
| Primary language | English (U.S.) |
| Primary category | Productivity |
| Secondary category | Utilities |
| Content rights | "Yes, it contains, shows, or accesses third-party content, and I have the necessary rights." See below |
| Age rating | 4+ (answers in [`age-rating.md`](age-rating.md)) |
| Price | Free (forge D-38: free release first) |
| Availability | All territories, after Alex's D-38 clearance check |

**Category reasoning:** Productivity is where people look for tools that make things (Shapr3D, uMake and slicer companions sit in Graphics & Design or Productivity). Graphics & Design is the alternative; Productivity fits the printer control and projects as well as the modeling. Alex picks.

**Content rights:** **Yes.** To paste into App Store Connect or the App Review notes:

Keep the MyMiniFactory and Thingiverse sentence only if the build sent to the store carries Thingforge's client IDs. They come from the gitignored `Config/Catalog.local.xcconfig`; `Config/Base.xcconfig` leaves them empty, and nothing in `.github/` sets them, so a build archived on CI shows neither site. Otherwise drop that sentence.

```
Thingforge contains, shows and accesses third-party content, and has the rights to all of it. Discover's Featured models are public-domain NASA models: their pictures and files come straight from NASA's own GitHub repository, with NASA's media guidelines on each model page. MyMiniFactory and Thingiverse appear only after a person signs in to each site on that site's own page; Thingforge then uses the site's official API through its registered app, shows each model's creator and license, and downloads files with the person's own account. Thingforge Originals and the demo samples are Thingforge's own (CC BY-NC-SA 4.0). The printer, process and filament profiles come from OrcaSlicer (AGPL-3.0), which Thingforge's slicer is built on. The generators' fonts are from Google Fonts, under the SIL Open Font License 1.1 or Apache-2.0. The optional on-device AI model, Qwen3.5 2B (Apache-2.0), is downloaded from Thingforge's own release only when the person asks.
```

What backs each claim, checked by `tools/store/check_listing.py`: a row of a `third-party.json` as `<repo>:<row id>`, or `<repo>:<kind>/*` for every row of a kind. SlicerKit's and Sampo3D's lists are read from the releases the app pins.

| Claim | Backed by |
|---|---|
| Thingforge Originals and the demo samples are Thingforge's own (CC BY-NC-SA 4.0) | our own |
| The printer, process and filament profiles come from OrcaSlicer (AGPL-3.0) | `slicerkit:orcacore` |
| The generators' fonts are from Google Fonts, under the SIL Open Font License 1.1 or Apache-2.0 | `sampo-3d:font/*` |
| Qwen3.5 2B (Apache-2.0) | `forge-ios:qwen3-5-2b` |

## Version information

### Promotional text (170, can change without a new build)

```
Make a part from a scan, photos or a few numbers, slice it right on your iPhone or iPad, and send it to your Klipper or OctoPrint printer. No account, no tracking.
```

### Description (4000)

```
Thingforge takes you from an idea to a printed part, on your iPhone or iPad.

MAKE IT
• Scan an object with Object Capture, measure with LiDAR, or start from photos and a few numbers.
• Make a part from a few settings: a name keychain, a name plate, a spacer, a round holder, a box with a lid and more.
• Describe a part in words and let AI suggest its sizes, which you check and adjust. Every value AI picks is marked, and you decide.
• Open STL, 3MF and OBJ files from Files, iCloud Drive or the share sheet.

SLICE IT
• A full slicer on your device, built on the open-source OrcaSlicer engine.
• Printer, process and filament profiles, with layer height, infill and supports up front.
• See print time, filament and layers, preview the toolpaths, and check the G-code before it goes anywhere.

PRINT IT
• Klipper printers through Moonraker, and OctoPrint. Or save the G-code to Files or an SD card: no printer connection needed.
• Every print you start from Thingforge begins with a quick Before Printing checklist, so nothing starts by surprise.
• Follow the print from the Lock Screen and Dynamic Island, and ask Siri how it's going.

YOUR FILES, YOUR WAY
• Library reads your own folders, in iCloud Drive or on your device, as they are. Thingforge never moves, renames or deletes your files.
• Every slice of a model in your Library is saved in its project with the settings it used, so you can print it again.

PRIVATE BY DEFAULT
• No account, no ads, no tracking. Thingforge collects nothing.
• On-device AI: Apple's model or Thingforge's own. If you'd like Claude instead, use your own Anthropic key: requests go straight from your device to Anthropic.

USE AS MUCH OR AS LITTLE AS YOU WANT
Every tab works on its own. Slice without a printer, watch a printer without a projects folder, or try everything first with the sample projects and simulated printer in Settings › Demo Mode.

Built for iPhone and iPad, with layouts for every window size.

Thingforge is open source (AGPL-3.0): github.com/h3ckman/forge-ios
```

### Keywords (100, comma-separated, no spaces after commas)

```
3D printing,slicer,3D scan,Klipper,G-code,maker,OctoPrint,Moonraker,STL,3MF,printer,filament,CAD
```

From the plan (forge `docs/plans/thingforge-brand-and-release.md` step 6), plus OctoPrint, Moonraker, STL, 3MF, printer, filament and CAD to fill the 100 characters. Words already in the name or subtitle ("scan", "print", "design", "slice") are indexed anyway, so the list avoids repeating them; "3D printing" and "3D scan" stay because the multi-word phrases rank. Klipper, OctoPrint and Moonraker are open-source projects the app works with (nominative use); Alex decides whether to keep third-party names in keywords (App Review guideline 2.3.7 allows terms that describe the app's function, not competitor app names).

### Support URL

`https://thingforge.app/support`

Plan: a static page on the same GitHub Pages site as the privacy page (forge plan step 6, "Support URL, marketing page"), saying: email `support@thingforge.app`, the GitHub issues link for bugs, the help pages that are in the app, and where to get the source. Until the site is up, App Store Connect accepts `mailto:` only for the copyright line, not the Support URL, so the page must exist before submission.

### Marketing URL (optional)

`https://thingforge.app`

### Version and copyright

| Field | Value |
|---|---|
| Version | `0.1.0` (from `MARKETING_VERSION`) |
| Copyright | `2026 Thingforge contributors` |
| What's New | `python3 ../forge/tools/release/notes.py --format appstore` over the release's PRs (forge D-57) |

## App Review information

See [`app-review.md`](app-review.md): no sign-in, the demo mode, and the notes to paste.

## Screenshots

Made by the UI tests, not by hand: [`screenshots/README.md`](screenshots/README.md).
