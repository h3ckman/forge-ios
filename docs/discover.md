# Discover and the catalogue

_Status: the catalogue layer (`CatalogKit`) with Featured, Thingforge Originals, Saved and Recent ([#106](https://github.com/h3ckman/forge-ios/issues/106)); the Discover home ([#107](https://github.com/h3ckman/forge-ios/issues/107)) and catalogue search ([#108](https://github.com/h3ckman/forge-ios/issues/108)) next. Sites through their official APIs (MyMiniFactory, Thingiverse) come from forge D-59's work. Decisions: forge D-33 (Discover), D-23 (licences), D-24 (private by default), D-36 (works alone), D-59 (sign-in per site)._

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
| `CatalogContentFilter` | The content policy's filter: blocked words in titles and tags, blocked flags (adult by default). The word list comes from forge `catalog/content-filter.json` (D-59) |
| `CatalogCache`, `CachingProvider` | Metadata only (homes, pages, items) with an age limit, in memory and in a folder. Downloads pass straight through: files and download links are never cached |
| `ShapeRecipe` | An Original's shape (box, cylinder, tube, hex prism, cone, pyramid) and its parameters with ranges and rules; builds a watertight mesh in mm, Z up, on the bed |

### The sources so far
| Source | Provider | Content |
|---|---|---|
| Featured | `FeaturedProvider` | forge [`catalog/featured.json`](https://github.com/h3ckman/forge/blob/main/catalog/featured.json): nine public-domain NASA models (sizes measured from the files, none test-printed yet), the today stories, two rows |
| Thingforge Originals | `OriginalsProvider` | forge `catalog/originals.json`: seven simple shapes built on the device, adjustable (calibration cube, first-layer square, cylinder, round spacer, hex prism, cone, pyramid). CC BY-NC-SA 4.0 (D-23) |
| Saved | `SavedProvider` over `SavedItems` | What the person saved: metadata snapshots in one JSON file on the device |
| Recent | `ListProvider` | The app's recent projects and imports, read fresh each time |

The Featured, Originals and category files ship in the package (`Content/`, copied by `Packages/CatalogKit/sync-catalog.py` with the forge commit in `SOURCE`; CI's *Catalogue matches forge* job checks the copy), so opening Discover asks no server. Card images load from where the list points (NASA's GitHub repository for the first set).

### Adding a source
1. A `CatalogProvider` conformance, in its own file, that maps the site's objects to `CatalogItem`: the site's key as `id.key`, the licence through `CatalogLicense.normalized` plus the site's permission flags, the site's categories onto forge `catalog/categories.json` ids, `flags` for adult and paid items, the site's page as `pageURL`.
2. `source.kind = .site`, `source.attribution` for what the site's terms ask apps to show; capabilities that match what the API allows (`.linkOnly` when there are no downloads, `.needsSignIn` when downloads need the person's account); `status` reporting sign-in.
3. `download(_:of:)` resolving signed or expiring links at the moment of download, with the person's token in `headers`. Never put API keys in the app binary (D-33).
4. Wrap it in `CachingProvider` and add it to the app's `Catalog` after Thingforge's own sources. Search, the home's rows, categories and the model page pick it up from its capabilities.
5. Tests with recorded responses, like PrinterKit's connectors.
