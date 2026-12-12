# The Thingforge name and identifiers on device (2026-12-12)

**Frozen report.** What the renamed app ([h3ckman/forge-ios#87](https://github.com/h3ckman/forge-ios/issues/87), forge D-58) shows and registers, checked on a private iPhone 18 Pro Max simulator and a private iPad Pro 13-inch (M5) simulator (iOS 27.2), with the Debug build from the app tests.

## At runtime
| | iPhone | iPad |
|---|---|---|
| Bundle ID (`simctl listapps`) | `app.thingforge` | `app.thingforge` |
| Display name | Thingforge | Thingforge |
| App group container | `group.app.thingforge` | `group.app.thingforge` |
| Running process | `UIKitApplication:app.thingforge` | `UIKitApplication:app.thingforge` |

Extensions in the built app: `app.thingforge.widgets`, `.share`, `.preview`, `.thumbnail`, each displayed as Thingforge; the share extension and the app carry `ForgeAppGroup = group.app.thingforge`.

## Screens
The icon is still the placeholder (plan step 3). The badge colour predates `accentText` (#89), which these builds didn't include yet.

| | iPhone | iPad |
|---|---|---|
| Home Screen | ![iPhone Home Screen](2026-12-12-thingforge-name/iphone-home-screen.png) | ![iPad Home Screen](2026-12-12-thingforge-name/ipad-home-screen.png) |
| First launch | ![iPhone welcome](2026-12-12-thingforge-name/iphone-welcome.png) | ![iPad welcome](2026-12-12-thingforge-name/ipad-welcome.png) |

## A free team's prefix still wins
`xcodebuild -showBuildSettings` for the Forge target, without and with Alex's local `Signing.local.xcconfig` (its prefix `com.alexheck`, the personal-team entitlements):

| Setting | Committed | With the local file |
|---|---|---|
| `PRODUCT_BUNDLE_IDENTIFIER` | `app.thingforge` | `com.alexheck` |
| `FORGE_APP_GROUP` | `group.app.thingforge` | `group.com.alexheck` |
| `FORGE_ICLOUD_CONTAINER` | `iCloud.app.thingforge` | `iCloud.com.alexheck` |
| `CODE_SIGN_ENTITLEMENTS` | `App/Forge.entitlements` | `App/Forge-PersonalTeam.entitlements` |
