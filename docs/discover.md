# Discover and the catalogue

_Status: built: the catalogue layer (`CatalogKit`, [#106](https://github.com/h3ckman/forge-ios/issues/106)), the Discover home and model pages ([#107](https://github.com/h3ckman/forge-ios/issues/107)), and Search across catalogue sources ([#108](https://github.com/h3ckman/forge-ios/issues/108)). MyMiniFactory and Thingiverse are wired in with Settings › Discover › Sources and hiding; Thingforge's apps are registered and both were tested signed in on a simulator on 2026-12-12 (sign-in, search, model page, download to the Workspace). Builds without the local catalogue config leave them off ([#105](https://github.com/h3ckman/forge-ios/issues/105), forge#12). Decisions: forge D-33 (Discover), D-23 (licences), D-24 (private by default), D-36 (works alone), D-59 (sign-in per site)._

## The home (`App/Sources/Discover`)
App Store–like but calmer, system controls only, laid out by window width (D-25):
1. **Stories:** cards from Featured's `stories` (picture, kicker, headline, a line), paging sideways; one across on iPhone, two or three on iPad.
2. **Rows**, each with See All into a grid that loads more as you scroll: Featured's first list (Space, from NASA), **Simple shapes** (Originals, drawn on the device), **Recent projects** (opens Projects; hidden when there are none), **Saved** (teaches the bookmark when empty), Featured's other lists, then any other source's rows in the catalogue's order.
3. **Browse by category:** list rows for the shared categories any source has, each a page grouped by source.
4. **From other sites:** how to share a page from Safari into Projects (D-33 stage 1), then when the Featured list was updated.

Every card shows the picture, title, creator, licence in a word or two, and, when the selected printer has a build volume, whether it fits (turning 90° on the bed counts).

**The model page:** pictures (or the shape, redrawn as its sizes change), title, creator, source, summary; **Open in Workspace** (downloads the first file straight from the source, scales inches to millimetres, puts it on a plate; Originals build on the device) and **Add to Projects** (a new project with the files and `forge.json` `sources` carrying the source URL, author and licence, through the share sheet's filing code); Save and Share in the toolbar. Sections: Sizes (Originals' parameters with their ranges and rules), Fit, Licence in plain words (sell prints, remix, credit, share-alike, the licence link, extra terms), Printing notes (and whether Thingforge test-printed it), Files (each opens on its own), Links.

**Search** (the Search tab) asks every source at once and shows each source's results as they arrive, five each with See All, then help pages. A signed-out site says how to sign in; a slow one says it didn't answer, without holding up the rest.
- **Scopes:** once a site is signed in, a scope bar (SwiftUI `searchScopes`) offers All, Thingforge (its own sources) and each site. A scope limits which sources are asked, so one site's search doesn't spend the others' rate limits.
- **Fit badge:** when a printer with a build volume is selected and the result has a size, the row shows "Fits", "Fits turned" or "Too big", using List's `.badge`. The size comes from the item itself or its largest file; MyMiniFactory's free-text `dimensions` is read as millimetres unless it says cm or in. Thingiverse sends no sizes.
- **Licences:** a row leaves out a licence it doesn't know; Thingiverse listings carry none, and the model page loads it.

Not yet: an on-device time and filament estimate per model (needs a slice per model; after SlicerKit's `estimate()`), Print straight from the model page (today: Open in Workspace, then Print), opening a downloaded inch file from Projects at the right scale (the `units` aren't in `forge.json` yet), localized catalogue text.

## The catalogue layer (`Packages/CatalogKit`)
Portable (Foundation only, built and tested on Linux, MPL-2.0), so Android can share it. One model of a catalogue whatever the source:

| Type | What it is |
|---|---|
| `CatalogItem` | One model, normalized: `id` (source + the source's key), title, summary, `creator`, `license`, `images`, `files` (URL, format, size, `units`, `dimensions` in mm), `links`, `pageURL`, `dimensions`, `tags`, `categories` (shared ids), `notes`, `testPrinted`, `material`, `nozzle`, `printSettings` (SlicerKit common-setting ids), `created`, `published`, `basedOn` (a remix's parent), `shape` (Originals), `metrics`, `flags` (adult, paid, remix), `extras`. `access` says how to get it: `.download`, `.build` or `.link`. Its JSON is forge's shared catalogue item ([`spec/catalog-item.schema.json`](https://github.com/h3ckman/forge/blob/main/spec/catalog-item.md), D-29), for the bundled lists, the cache and Saved alike; items saved in the earlier shape still load |
| `CatalogLicense` | SPDX id (or `public-domain`, `unknown`), name, URL, extra `terms`; answers `allowsCommercialUse`, `allowsDerivatives`, `requiresAttribution`, `isShareAlike`. `CatalogLicense.normalized("Creative Commons - Attribution - Non-Commercial")` reads sites' licence strings; a site's own permission flags (`commercial`, `derivatives`) win over the id |
| `CatalogProvider` | A source: `source` (id, name, kind, the attribution its terms ask for), `capabilities`, `status` (ready, needs sign-in, unavailable), `home()` (stories and rows), `categories()`, `items(matching:after:)` (search, category or collection, with cursors), `item(_:)`, `download(_:of:)` (the request that fetches a file now, with the person's token if the site needs one) |
| `CatalogCapabilities` | search, browse, home, download, linkOnly, needsSignIn, build, paging, network. The UI asks for these, never for a provider type |
| `Catalog` | The connected providers as one: the joined home (a failing source is left out and named), categories across sources, an item by id, and `search` |
| `FederatedSearch` | One query to every provider at once, each with a timeout; results grouped by source (with each source's error, such as `needsSignIn`), `stream` for showing groups as they arrive, `merged` for one list taking turns between sources, `more(from:)` for the next page of one source |
| `CatalogContentFilter` | The content policy's filter (forge `docs/content-policy.md`): blocked words and phrases in titles and tags, blocked flags (adult by default; the policy adds paid), single items taken down, and blocked searches. `CatalogContentFilter.bundled()` loads the policy from forge `catalog/content-filter.json` |
| `CatalogCache`, `CachingProvider` | Metadata only (homes, pages, items) with an age limit, in memory and in a folder. Downloads pass straight through: files and download links are never cached |
| `ShapeRecipe` | An Original's shape (box, cylinder, tube, hex prism, cone, pyramid) and its parameters with ranges and rules; builds a watertight mesh in mm, Z up, on the bed |

### The sources so far
| Source | Provider | Content |
|---|---|---|
| Featured | `FeaturedProvider` | forge [`catalog/featured.json`](https://github.com/h3ckman/forge/blob/main/catalog/featured.json): nine public-domain NASA models (sizes measured from the files, none test-printed yet), the today stories, two rows |
| Thingforge Originals | `OriginalsProvider` | forge `catalog/originals.json`: seven simple shapes built on the device, adjustable (calibration cube, first-layer square, cylinder, round spacer, hex prism, cone, pyramid). CC BY-NC-SA 4.0 (D-23) |
| Saved | `SavedProvider` over `SavedItems` | What the person saved: metadata snapshots in one JSON file on the device |
| Recent | `ListProvider` | The app's recent projects and imports, read fresh each time |
| MyMiniFactory | `MyMiniFactoryProvider` | Search, featured and newest rows, objects with files; the person's own sign-in (below). Off until configured |
| Thingiverse | `ThingiverseProvider` | Search, featured and popular, things with licence and files; the person's own sign-in. Off until configured |

The Featured, Originals and category files ship in the package (`Content/`, copied by `Packages/CatalogKit/sync-catalog.py` with the forge commit in `SOURCE`; CI's *Catalogue matches forge* job checks the copy), so opening Discover asks no server. Featured and Originals are format 2 of the lists: their items are shared catalogue items. The same script copies forge's catalogue item examples into the tests, which decode and round-trip every one. Card images load from where the list points (NASA's GitHub repository for the first set).

### Sites, through the person's own sign-in (forge D-59)
Each person signs in to each site; the app then asks the site directly with that token. No catalogue key or secret is in the app, and nothing goes through Thingforge or the hub.
- **Sign-in:** `provider.signIn` is the site's page (`SiteSignIn`: client ID, redirect `app.thingforge://oauth/<site>`, state); `CatalogKitApple`'s `WebSiteSignIn` opens it in the system sign-in sheet; `provider.completeSignIn(callback:state:)` reads the token and keeps it in `KeychainSiteTokenStore` (this device only, never synced). `signOut()` forgets it.
- **MyMiniFactory:** implicit grant (a 10-minute token on mobile), then its mobile login for a 2-hour token refreshed with the device id. The client key is the app's slug (`thingforge`), also its client id. MyMiniFactory answers the mobile login with `null` for this key until it enables it, so the app keeps the short token and people sign in again when it runs out. Search asks for free models only (`store=0`): unfiltered results are mostly paid store models, which the content policy hides. Files carry download links only for a signed-in person.
- **Thingiverse:** implicit grant (works without a broker); if Thingiverse stops allowing it, set a token broker URL and sign-in uses the code grant through it (`POST <broker>/v1/oauth/thingiverse/token`), the broker holding the secret and keeping nothing. 300 requests per five minutes per person.
- **Mapping:** licences through `CatalogLicense.normalized` with the sites' own flags winning (MyMiniFactory's own rights lists become "MyMiniFactory licence" with the list as terms) (MyMiniFactory `licenses[]`, Thingiverse `allows_derivatives`); Thingiverse's `is_nsfw` → `.adult`, a price → `.paid`, remixes → `.remix`; categories by their words onto the shared ids (`SiteCategories`); only printable files (STL, 3MF, OBJ, STEP, G-code). Downloads carry the token in a header and are never cached.
- **In the app:** `DiscoverSites` (App/Sources/Discover) builds the providers this build has client IDs for and keeps which ones the person turned on. Settings › Discover › **Sources** lists them with Sign In / Sign Out (SwiftUI's `webAuthenticationSession`, shared browser session) and links to browse other sites in Safari; signing in turns a site on, and `DiscoverModel.setSites` rebuilds the catalogue with it after Thingforge's own sources, wrapped in `CachingProvider`. A signed-out site isn't in the catalogue at all, so Search shows no sign-in line until someone has turned one on.
- **Reports and hiding:** a site model's page has a ⋯ menu: *Report on <site>…* (opens the model's page, where the site's Report button is), *Hide This Model*, *Hide Models by <creator>*. Hidden models and creators live in UserDefaults on this device and join the policy as the catalogue's filter; Settings › Discover › **Hidden** undoes them. The policy filter (`CatalogContentFilter.bundled()`) applies to every source.
- **Configuration:** Info.plist keys from `Config/Catalog.local.xcconfig` (gitignored; `Catalog.local.xcconfig.example`), read by `CatalogSiteConfig.main`. A site without a client ID isn't offered. How Alex registers the apps: forge `docs/guides/catalogue-sources.md`.
- **Tests:** `SiteProviderTests` with small hand-written responses shaped like the sites' live answers (`Tests/CatalogKitTests/Fixtures`), checked against them on 2026-12-12; real answers aren't committed (they hold creators' text and images).
- **Branding:** sources are named in text (`source.name`, "by @name on Thingiverse"); no logos until the sites give written permission (forge `research/catalogue-apis.md` › Brand rules).

### Adding a source
1. A `CatalogProvider` conformance, in its own file, that maps the site's objects to `CatalogItem`: the site's key as `id.key`, the licence through `CatalogLicense.normalized` plus the site's permission flags (a site's own licence is `LicenseRef-<Site>` with its rights as `terms`, and grants only what `commercial` and `derivatives` say), the site's categories onto forge `catalog/categories.json` ids, `flags` for adult and paid items, the site's page as `pageURL`.
2. `source.kind = .site`, `source.attribution` for what the site's terms ask apps to show; capabilities that match what the API allows (`.linkOnly` when there are no downloads, `.needsSignIn` when downloads need the person's account); `status` reporting sign-in.
3. `download(_:of:)` resolving signed or expiring links at the moment of download, with the person's token in `headers`. Never put API keys in the app binary (D-33).
4. Wrap it in `CachingProvider` and add it to the app's `Catalog` after Thingforge's own sources. Search, the home's rows, categories and the model page pick it up from its capabilities.
5. Tests with recorded responses, like PrinterKit's connectors.
