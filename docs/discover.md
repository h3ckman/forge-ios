# Discover and the catalogue

_Status: the catalogue layer (`CatalogKit`) with Featured, Thingforge Originals, Saved and Recent ([#106](https://github.com/h3ckman/forge-ios/issues/106)); the Discover home ([#107](https://github.com/h3ckman/forge-ios/issues/107)) and catalogue search ([#108](https://github.com/h3ckman/forge-ios/issues/108)) next. MyMiniFactory and Thingiverse providers are built and tested but off until Thingforge's apps are registered with the sites ([#105](https://github.com/h3ckman/forge-ios/issues/105), forge#12). Decisions: forge D-33 (Discover), D-23 (licences), D-24 (private by default), D-36 (works alone), D-59 (sign-in per site)._

## The catalogue layer (`Packages/CatalogKit`)
Portable (Foundation only, built and tested on Linux, MPL-2.0), so Android can share it. One model of a catalogue whatever the source:

| Type | What it is |
|---|---|
| `CatalogItem` | One model, normalized: `id` (source + the source's key), title, summary, `creator`, `license`, `images`, `files` (URL, format, size, `units`, `dimensions` in mm), `links`, `pageURL`, `dimensions`, `tags`, `categories` (shared ids), `notes`, `testPrinted`, `published`, `shape` (Originals), `metrics`, `flags` (adult, paid, remix), `extras`. `access` says how to get it: `.download`, `.build` or `.link` |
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

The Featured, Originals and category files ship in the package (`Content/`, copied by `Packages/CatalogKit/sync-catalog.py` with the forge commit in `SOURCE`; CI's *Catalogue matches forge* job checks the copy), so opening Discover asks no server. Card images load from where the list points (NASA's GitHub repository for the first set).

### Sites, through the person's own sign-in (forge D-59)
Each person signs in to each site; the app then asks the site directly with that token. No catalogue key or secret is in the app, and nothing goes through Thingforge or the hub.
- **Sign-in:** `provider.signIn` is the site's page (`SiteSignIn`: client ID, redirect `app.thingforge://oauth/<site>`, state); `CatalogKitApple`'s `WebSiteSignIn` opens it in the system sign-in sheet; `provider.completeSignIn(callback:state:)` reads the token and keeps it in `KeychainSiteTokenStore` (this device only, never synced). `signOut()` forgets it.
- **MyMiniFactory:** implicit grant (a 10-minute token on mobile), then its mobile login for a 2-hour token refreshed with the device id, only when Thingforge has a `client_key` MyMiniFactory says may ship. Without one, people sign in again when the short token runs out.
- **Thingiverse:** implicit grant; if Thingiverse no longer allows it, set a token broker URL and sign-in uses the code grant through it (`POST <broker>/v1/oauth/thingiverse/token`), the broker holding the secret and keeping nothing. 300 requests per five minutes per person.
- **Mapping:** licences through `CatalogLicense.normalized` with the sites' own flags winning (MyMiniFactory `licenses[]`, Thingiverse `allows_derivatives`); Thingiverse's `is_nsfw` → `.adult`, a price → `.paid`, remixes → `.remix`; categories by their words onto the shared ids (`SiteCategories`); only printable files (STL, 3MF, OBJ, STEP, G-code). Downloads carry the token in a header and are never cached.
- **Configuration:** Info.plist keys from `Config/Catalog.local.xcconfig` (gitignored; `Catalog.local.xcconfig.example`), read by `CatalogSiteConfig.main`. A site without a client ID isn't offered. How Alex registers the apps: forge `docs/guides/catalogue-sources.md`.
- **Tests:** `SiteProviderTests` with hand-written responses shaped like the sites' documentation (`Tests/CatalogKitTests/Fixtures`); replace them with recorded ones after forge#12's hands-on checks.
- **Branding:** sources are named in text (`source.name`, "by @name on Thingiverse"); no logos until the sites give written permission (forge `research/catalogue-apis.md` › Brand rules).

### Adding a source
1. A `CatalogProvider` conformance, in its own file, that maps the site's objects to `CatalogItem`: the site's key as `id.key`, the licence through `CatalogLicense.normalized` plus the site's permission flags, the site's categories onto forge `catalog/categories.json` ids, `flags` for adult and paid items, the site's page as `pageURL`.
2. `source.kind = .site`, `source.attribution` for what the site's terms ask apps to show; capabilities that match what the API allows (`.linkOnly` when there are no downloads, `.needsSignIn` when downloads need the person's account); `status` reporting sign-in.
3. `download(_:of:)` resolving signed or expiring links at the moment of download, with the person's token in `headers`. Never put API keys in the app binary (D-33).
4. Wrap it in `CachingProvider` and add it to the app's `Catalog` after Thingforge's own sources. Search, the home's rows, categories and the model page pick it up from its capabilities.
5. Tests with recorded responses, like PrinterKit's connectors.
