# Discover and the catalog

**Status:** Current · **Updated:** 2026-12-23 · [h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428)

Discover finds models to print: Thingforge's own picks and Originals, which need no account, and the sites a person signs in to. Search asks every source at once. Both sit on one catalog layer, `CatalogKit`. Decisions: forge D-33 (Discover), D-23 (licenses), D-24 (private by default), D-36 (works alone), D-59 (sign-in per site). How each screen is built: [`ui/screens.md`](../ui/screens.md#discover-phase-2-d2), *The model page*, *Discover* and *Search*; the overhaul's plan: forge [`docs/plans/done/ui-overhaul/07-discover.md`](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/07-discover.md).

## The home (`App/Sources/Discover/Home`)
App Store–like but calmer, laid out by window width (D-25). `DiscoverHomeContent` builds it from the catalog's joined home, so it's tested without a screen. In order:
1. **Tips:** the sign-in card while this build can reach other sites and none is signed in (`DiscoverSignInTip`, shared with Search's landing, so closing one closes both; *Sign In* opens Settings › Discover › Sources in a sheet), and the tour's tip.
2. **Stories**, full-width cards paging one at a time, mixing sources: Thingforge's own stories (NASA's for now), a signed-in site's picks with a picture ("From MyMiniFactory"), and one of Thingforge's Originals.
3. **Shelves** with *See All*: **Featured** (Thingforge's picks and each signed-in site's picks in turn), **Thingforge Originals**, **Continue** (the latest projects, each with the picture Library draws of its model and opening in Library; hidden when there are none), one shelf per signed-in site (*New on MyMiniFactory*, *Popular on Thingiverse*), Thingforge's other lists (*Space, from NASA*, kits), and **Saved** once something is saved.
4. **Browse by Category:** tiles that open a category in Discover's own stack, with a shelf per source.
5. **From Other Sites:** a card on sharing a page from Safari into Library (the share extension's *Save to Thingforge*), then the date the Featured list was updated.

A source that fails keeps its place, with what went wrong and *Try Again*, or *Sign In* when the site wants it. Offline, the home says so and that Library and printers on this network still work.

Every card shows the picture, title, creator, license in a word or two, and, when the selected printer has a build volume, whether it fits (turned 90° on the bed counts). Its context menu offers Save, Share and Hide This Model.

## The model page (`App/Sources/ModelPage`)
Shared by Discover, Search and Library. Pictures full bleed under the bar, with *View in 3D* over them; the name, "by" the creator and "From" the source; then the actions, stacked:
- **Print…** (filled) puts the model on a new plate: it downloads the first file straight from the source, checks it against the source's checksum when there is one, unpacks a zip archive and reads inches as millimeters. An Original is built on the device by Sampo3D's geometry core at the chosen sizes.
- **Download** files the model into a new Library project, with `forge.json`'s `sources` carrying the source URL, creator and license; it then reads *In Library*. A model a site offers only as a link has **Get on <Site>** instead.
- **Share**, and **Save** (*Saved* once saved).

Then the facts and fit, an Original's **Sizes** (its generator's settings, with the core's ranges and checks in words), the description, the license in plain words (selling prints, remixing, credit, share-alike, the license link, extra terms), the maker's instructions and printing notes (and whether Thingforge test-printed it), Files (each opens in 3D on its own) and Links. A site's model has a menu with *Report on <Site>…*, *Hide This Model* and *Hide Models by <name>*. View in AR is on the plate only.

## Search (`App/Sources/Search`)
Search is the tab in its own circle at the end of the tab bar. Its field, "Models, Library, Printer and Help", sits on the tab at compact width and in the page's drawer at regular width. Another tab's *Search everywhere for "…"* sets `AppRouter.searchQuery`, which switches to Search and fills its field.

**The landing, before typing:** every part works alone (D-36).
1. The sign-in card, as on Discover.
2. **Suggested:** a shelf of models from Featured, so the categories under it show on the first screen.
3. **Recent Searches:** the latest three, with *Clear* and *See All* (up to 20, kept on this device).
4. **Browse by Category:** a tile for each shared category (forge `catalog/categories.json`).
5. **Sources:** Featured, Thingforge Originals ("Sized on your device"), then each site this build can reach, signed in or with *Sign In*.
6. **Your Library:** Models, G-code, Scans and Folders with counts; each opens Library.
7. **Printer**, when one is set up: Files, Macros and History, each shown when the connection has the capability. These pages only read: starting a file needs the preflight (D-17) and a macro moves the printer, so both stay on the Printer tab.
8. **Help:** every help page.

**Results** ask every source at once and show each one as it arrives: a **Top Result**, **Your Library**, each source's models with *See All*, then **Printer Files** (the selected printer's files, matched by name) and **Help**, the last two in scope All only. A signed-out site says how to sign in; a slow one says it didn't answer, without holding up the rest. No results is the system's empty search page.
- **Scopes:** once a site is signed in, All, Thingforge (its own sources) and each site. A scope limits which sources are asked, so one site's search doesn't spend the others' rate limits.
- **Fit:** when a printer with a build volume is selected and the result has a size, the row shows "Fits", "Fits turned" or "Too big". The size comes from the item or its largest file; MyMiniFactory's free-text `dimensions` is read as millimeters unless it says cm or in. Thingiverse sends no sizes.
- **Licenses:** a row leaves out a license it doesn't know; Thingiverse listings carry none, and the model page loads it.

## Not built yet
- A daily Featured list fetched from forge (`featured.json` ships inside the app today), and an offline Discover feed.
- On-device time and filament estimates on model pages (a slice per model, after SlicerKit's `estimate()`).
- Marking which pictures are photos of real prints.
- Localized catalog text; in Search, Settings pages among the results, and printing a printer file or running a macro from its page (both go through the Printer tab).

## The catalog layer (`Packages/CatalogKit`)
Portable (Foundation only, built and tested on Linux, MPL-2.0), so Android can share it. One model of a catalog whatever the source:

| Type | What it is |
|---|---|
| `CatalogItem` | One model, normalized: `id` (source + the source's key), title, summary, `instructions`, `creator`, `license`, `images`, `files` (URL, format, size, `units`, `dimensions` in mm, `thumbnail`, `modified`, `downloads`, `checksum` as `algorithm:hex`; `isArchive` for zip), `links`, `pageURL`, `dimensions`, `tags`, `categories` (shared ids), `notes`, `testPrinted`, `material`, `nozzle`, `printMinutes`, `filamentGrams`, `testPrinter`, `parts`, `printSettings` (SlicerKit common-setting ids), `created`, `published`, `modified`, `basedOn` (a remix's parent), `generator` (an Original that's a generator preset: id, version, values; with no files, the app builds it), `metrics` (likes, downloads, makes, views, comments, remixes, collects), `flags` (adult, paid, remix, presupported, ai-generated, staff-pick), `extras`; `creator` has a name, profile and picture. `access` says how to get it: `.download`, `.build` or `.link`. Its JSON is forge's shared catalog item ([`spec/catalog-item.schema.json`](https://github.com/h3ckman/forge/blob/main/spec/catalog-item.md), D-29), for the bundled lists, the cache and Saved alike; items saved in the earlier shape still load, and an Original saved with the old `shape` reads as its Basic Shape generator |
| `CatalogLicense` | SPDX id (or `public-domain`, `unknown`), name, URL, extra `terms`; answers `allowsCommercialUse`, `allowsDerivatives`, `requiresAttribution`, `isShareAlike`. `CatalogLicense.normalized("Creative Commons - Attribution - Non-Commercial")` reads sites' license strings; a site's own permission flags (`commercial`, `derivatives`) win over the id |
| `CatalogProvider` | A source: `source` (id, name, kind, the attribution its terms ask for), `capabilities`, `status` (ready, needs sign-in, unavailable), `home()` (stories and rows), `categories()`, `items(matching:after:)` (search, category or collection, with cursors), `item(_:)`, `download(_:of:)` (the request that fetches a file now, with the person's token if the site needs one) |
| `CatalogCapabilities` | search, browse, home, download, linkOnly, needsSignIn, build, paging, network. The UI asks for these, never for a provider type |
| `Catalog` | The connected providers as one: the joined home (a failing source is left out and named), categories across sources, an item by id, and `search` |
| `FederatedSearch` | One query to every provider at once, each with a timeout; results grouped by source (with each source's error, such as `needsSignIn`), `stream` for showing groups as they arrive, `merged` for one list taking turns between sources, `more(from:)` for the next page of one source |
| `CatalogContentFilter` | The content policy's filter (forge `docs/content-policy.md`): blocked words and phrases in titles and tags, blocked flags (adult by default; the policy adds paid), single items taken down, and blocked searches. `CatalogContentFilter.bundled()` loads the policy from forge `catalog/content-filter.json` |
| `CatalogCache`, `CachingProvider` | Metadata only (homes, pages, items) with an age limit, in memory and in a folder. Downloads pass straight through: files and download links are never cached |

### The sources so far
| Source | Provider | Content |
|---|---|---|
| Featured | `FeaturedProvider` | forge [`catalog/featured.json`](https://github.com/h3ckman/forge/blob/main/catalog/featured.json): nine public-domain NASA models (sizes measured from the files, none test-printed yet), the today stories, two rows |
| Thingforge Originals | `OriginalsProvider` | forge `catalog/originals.json`: designed models as 3MF files with pictures, print time and filament, built by forge `catalog/originals/build.py` and downloaded from forge on GitHub (fifteen: useful prints, D&D pieces, Gridfinity, print-in-place; the presets name their generator), and seven simple shapes built on the device by Sampo3D's core as presets of its Basic Shape generator, adjustable (calibration cube, first-layer square, cylinder, round spacer, hex prism, cone, pyramid). CC BY-NC-SA 4.0 (D-23) |
| Saved | `SavedProvider` over `SavedItems` | What the person saved: metadata snapshots in one JSON file on the device |
| Recent | `ListProvider` | The app's recent projects and imports, read fresh each time |
| MyMiniFactory | `MyMiniFactoryProvider` | Search, featured and newest rows, objects with files; the person's own sign-in (below). Off until configured |
| Thingiverse | `ThingiverseProvider` | Search, featured and popular, things with license and files; the person's own sign-in. Off until configured |

The Featured, Originals and category files ship in the package (`Content/`, copied by `Packages/CatalogKit/sync-catalog.py` with the forge commit in `SOURCE`; CI's *Catalogue matches forge* job checks the copy), so opening Discover asks no server. Featured and Originals are format 2 of the lists: their items are shared catalog items. The same script copies forge's catalog item examples into the tests, which decode and round-trip every one. Card images load from where the list points (NASA's GitHub repository for the first set).

### Sites, through the person's own sign-in (forge D-59)
Each person signs in to each site; the app then asks the site directly with that token. No catalog key or secret is in the app, and nothing goes through Thingforge or the hub.
- **Sign-in:** `provider.signIn` is the site's page (`SiteSignIn`: client ID, redirect `app.thingforge://oauth/<site>`, state); `CatalogKitApple`'s `WebSiteSignIn` opens it in the system sign-in sheet; `provider.completeSignIn(callback:state:)` reads the token and keeps it in `KeychainSiteTokenStore` (this device only, never synced). `signOut()` forgets it.
- **MyMiniFactory:** implicit grant (a 10-minute token on mobile), then its mobile login for a 2-hour token refreshed with the device id. The client key is the app's slug (`thingforge`), also its client id. MyMiniFactory answers the mobile login with `null` for this key until it enables it, so the app keeps the short token and people sign in again when it runs out. Search asks for free models only (`store=0`): unfiltered results are mostly paid store models, which the content policy hides. Files carry download links only for a signed-in person.
- **Thingiverse:** implicit grant (works without a broker); if Thingiverse stops allowing it, set a token broker URL and sign-in uses the code grant through it (`POST <broker>/v1/oauth/thingiverse/token`), the broker holding the secret and keeping nothing. 300 requests per five minutes per person.
- **Mapping:** licenses through `CatalogLicense.normalized` with the sites' own flags winning (MyMiniFactory's own rights lists become "MyMiniFactory license" with the list as terms) (MyMiniFactory `licenses[]`, Thingiverse `allows_derivatives`); Thingiverse's `is_nsfw` → `.adult`, a price → `.paid`, remixes → `.remix`; categories by their words onto the shared ids (`SiteCategories`); only printable files (STL, 3MF, OBJ, STEP, G-code) and zip archives, which the app unpacks (`ArchiveImport` in ModelViewer: models, STEP, G-code and guides, flat, size-limited); Thingiverse's `hash` is MD5 and becomes `md5:` checksums the download is checked against (`CatalogKitApple`); its `zip_data` documents become links; `is_ai` → `.aiGenerated`, `is_featured` and MyMiniFactory's `featured` → `.staffPick`; `instructions` and MyMiniFactory's `printing_details` → `instructions`. Downloads carry the token in a header and are never cached.
- **In the app:** `DiscoverSites` (App/Sources/Discover) builds the providers this build has client IDs for and keeps which ones the person turned on. Settings › Discover › **Sources** lists them with Sign In / Sign Out (SwiftUI's `webAuthenticationSession`, shared browser session) and links to browse other sites in Safari; signing in turns a site on, and `DiscoverModel.setSites` rebuilds the catalog with it after Thingforge's own sources, wrapped in `CachingProvider`. A signed-out site isn't in the catalog at all, so results never ask it; Search's landing lists it under Sources with *Sign In*.
- **Reports and hiding:** a site model's page has a menu: *Report on <Site>…* (opens the model's page on the site, where its Report button is), *Hide This Model*, *Hide Models by <creator>*. Hidden models and creators live in UserDefaults on this device and join the policy as the catalog's filter; Settings › Discover › **Hidden** undoes them. The policy filter (`CatalogContentFilter.bundled()`) applies to every source.
- **Configuration:** Info.plist keys from `Config/Catalog.local.xcconfig` (gitignored; `Catalog.local.xcconfig.example`), read by `CatalogSiteConfig.main`. A site without a client ID isn't offered. How Alex registers the apps: forge `docs/guides/catalogue-sources.md`.
- **Tests:** `SiteProviderTests` with small hand-written responses shaped like the sites' live answers (`Tests/CatalogKitTests/Fixtures`), checked against them on 2026-12-12; real answers aren't committed (they hold creators' text and images).
- **Branding:** sources are named in text (`source.name`, "by @name on Thingiverse"); no logos until the sites give written permission (forge `research/catalogue-apis.md` › Brand rules).

### Adding a source
1. A `CatalogProvider` conformance, in its own file, that maps the site's objects to `CatalogItem`: the site's key as `id.key`, the license through `CatalogLicense.normalized` plus the site's permission flags (a site's own license is `LicenseRef-<Site>` with its rights as `terms`, and grants only what `commercial` and `derivatives` say), the site's categories onto forge `catalog/categories.json` ids, `flags` for adult and paid items, the site's page as `pageURL`.
2. `source.kind = .site`, `source.attribution` for what the site's terms ask apps to show; capabilities that match what the API allows (`.linkOnly` when there are no downloads, `.needsSignIn` when downloads need the person's account); `status` reporting sign-in.
3. `download(_:of:)` resolving signed or expiring links at the moment of download, with the person's token in `headers`. Never put API keys in the app binary (D-33).
4. Wrap it in `CachingProvider` and add it to the app's `Catalog` after Thingforge's own sources. Search, the home's rows, categories and the model page pick it up from its capabilities.
5. Tests with recorded responses, like PrinterKit's connectors.

