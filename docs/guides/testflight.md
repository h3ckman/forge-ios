# TestFlight: setting up and running the upload

**Status:** the pipeline is in place; it waits for Alex's setup below, 2026-12-12 ([h3ckman/forge-ios#92](https://github.com/h3ckman/forge-ios/issues/92), forge plan step 6 in [`thingforge-brand-and-release.md`](https://github.com/h3ckman/forge/blob/main/docs/plans/thingforge-brand-and-release.md)).

The **Tester release** workflow ([`.github/workflows/tester-release.yml`](../../.github/workflows/tester-release.yml)) turns one click into a TestFlight build. It archives the Release configuration, signs it with an App Store Connect API key and uploads it. Then it creates the GitHub pre-release `ios-v<version>` with the notes (forge D-57) and sets the build's TestFlight "What to Test". Only Alex runs it: shipping the app to anyone needs him (forge `CLAUDE.md`). Until the four secrets exist, a run ends green after a few seconds and its summary lists the missing ones; nothing is built, uploaded or released.

## What the workflow does
| Job | Runner | What |
|---|---|---|
| Secrets, version and notes | `ubuntu-latest` | [`tools/testflight/preflight.sh`](../../tools/testflight/preflight.sh) checks the secrets and that `MARKETING_VERSION` has no `ios-v` release yet. It then assembles the notes since the last `ios-v` tag with forge's `tools/release/notes.py`: release notes, App Store "What's New" and TestFlight "What to Test" |
| Archive, sign and upload | `APP_RUNNER` variable, else `xcode-27` | `xcodebuild archive` (Release, `generic/platform=iOS`, build number = the workflow's run number) with `-allowProvisioningUpdates` and the API key, so Xcode registers missing App IDs and makes or fetches certificates and profiles. Then `-exportArchive` with [`tools/testflight/ExportOptions.plist`](../../tools/testflight/ExportOptions.plist) (`app-store-connect`, automatic signing) and `xcrun altool --upload-app`. The key lives in the job's temp folder and is deleted at the end |
| GitHub release and What to Test | `ubuntu-latest` | `gh release create ios-v<version> --prerelease` with the notes, `whats-new.txt` and `what-to-test.txt`. [`tools/testflight/asc.py`](../../tools/testflight/asc.py) then waits (up to 35 minutes) for App Store Connect to process the build and sets its What to Test. If processing takes longer, the job warns and you paste `what-to-test.txt` from the release by hand |

The build number is the workflow's run number, so it rises on every run (skipped runs included) and the file keeps its name. One `ios-v` release per version: bump `MARKETING_VERSION` in `Config/Base.xcconfig` (in a PR) before the next tester build. Local builds are unaffected: they keep `Signing.local.xcconfig`'s team and prefix.

## Alex: one-time setup, in order
Steps 1 to 3 are on [developer.apple.com/account](https://developer.apple.com/account), signed in to the paid team; steps 4 to 6 on [appstoreconnect.apple.com](https://appstoreconnect.apple.com). Only the paid team ever registers `app.thingforge` (forge D-58); your free Personal Team keeps its own prefix.

### 1. The app group
**Certificates, IDs & Profiles › Identifiers › +** → **App Groups** → Continue.
- Description: `Thingforge`
- Identifier: `group.app.thingforge`
- Continue → Register.

### 2. The App IDs
**Identifiers › +** → **App IDs** → Continue → **App** → Continue.
- Description `Thingforge`, **Explicit** Bundle ID `app.thingforge`.
- Capabilities: tick **App Groups** and **Time Sensitive Notifications**. Leave iCloud off: the container `iCloud.app.thingforge` is defined in the project but not used yet.
- Continue → Register. Then open the new `app.thingforge` row: **App Groups › Configure** → tick `group.app.thingforge` → Continue → Save.

Repeat for the extension that shares the group, ticking only **App Groups** (configured with `group.app.thingforge` the same way):
- `app.thingforge.share`: Description `Thingforge Share`

The other three need no capabilities. Register them too, so the first run has nothing left to create:
- `app.thingforge.widgets`: `Thingforge Widgets`
- `app.thingforge.preview`: `Thingforge Preview`
- `app.thingforge.thumbnail`: `Thingforge Thumbnail`

### 3. The Team ID
**Membership details** → copy **Team ID** (ten characters). It becomes the `APPLE_TEAM_ID` secret.

### 4. The app record
**Apps › + › New App**:
- Platforms: **iOS**
- Name: `Thingforge: Make It Real`
- Primary Language: **English (U.S.)**
- Bundle ID: `Thingforge - app.thingforge` (from step 2)
- SKU: `thingforge-ios` (private, never shown; it can't change later)
- User Access: **Full Access**
- Create.

The rest of the listing waits for the store submission. Privacy, export compliance and the age rating are drafted in another session (pointers below).

### 5. The API key
**Users and Access › Integrations › App Store Connect API**. The first time, click **Request Access** and accept the terms (Account Holder only). Then **Team Keys › +** (or **Generate API Key**):
- Name: `Thingforge CI`
- Access: **Admin**. The brief said App Manager, but App Manager and Developer keys fail at the export with "Cloud signing permission error". Automatic signing on a CI machine uses Apple's cloud-managed distribution certificate, and API keys get that access only with the Admin role. App Store Connect has no checkbox to give it to a key with a lower role ([Apple forums](https://developer.apple.com/forums/thread/698117)). The key only ever lives in this repo's secrets.
- Generate. Then:
  - **Download API Key**: the `AuthKey_<KEYID>.p8` file. You can download it **only once**; keep it in your password manager, never in a repo.
  - Copy the **Key ID** (in the key's row) and the **Issuer ID** (above the table).

### 6. An internal testing group
Open the app › **TestFlight** › **Internal Testing** › **+**:
- Name the group `Alex`, and leave **Enable automatic distribution** on.
- Add yourself as a tester.

Every processed build then reaches the TestFlight app on your iPhone and iPad without a click.

### 7. The repository secrets
[github.com/h3ckman/forge-ios › Settings › Secrets and variables › Actions](https://github.com/h3ckman/forge-ios/settings/secrets/actions) › **New repository secret**, four times:

| Name | Value |
|---|---|
| `ASC_KEY_ID` | The Key ID from step 5 |
| `ASC_ISSUER_ID` | The Issuer ID from step 5 |
| `ASC_KEY` | The whole `.p8` file, from `-----BEGIN PRIVATE KEY-----` to `-----END PRIVATE KEY-----` |
| `APPLE_TEAM_ID` | The Team ID from step 3 |

Or from a terminal, which reads the key straight from the file:

```bash
gh secret set ASC_KEY -R h3ckman/forge-ios < ~/Downloads/AuthKey_XXXXXXXXXX.p8
```

```bash
gh secret set ASC_KEY_ID -R h3ckman/forge-ios
```

```bash
gh secret set ASC_ISSUER_ID -R h3ckman/forge-ios
```

```bash
gh secret set APPLE_TEAM_ID -R h3ckman/forge-ios
```

(Each prompts for its value.)

## Before the first upload (other sessions' work)
- **Export compliance:** `ITSAppUsesNonExemptEncryption = NO` in the app's `Info.plist` (plan step 6). Without it, the build stops at "Missing Compliance" in TestFlight until you answer the question once on the build's page.
- **Privacy:** the App Privacy answers and the privacy policy URL are drafted separately (plan step 6). Internal testing doesn't need them; external testing (a public link) needs the policy URL and Beta App Review.
- **AGPL:** each build is made from the commit its `ios-v` tag points to ([`app-store-compliance.md`](../app-store-compliance.md)). The Licenses screen comes before any external tester.

## Running it
**Actions › Tester release › Run workflow**, branch `main`:
- **since:** first release only, the commit to collect notes from. Use `3223b4f` (version 0.1.0 and D-57); later runs start from the last `ios-v` tag and ignore this.
- **intro:** optional opening paragraph for the release notes.

Or from a terminal:

```bash
gh workflow run tester-release.yml -R h3ckman/forge-ios -f since=3223b4f -f intro="The first Thingforge tester build."
```

A run takes about 20 to 40 minutes on GitHub's Mac runners, plus App Store Connect's processing. You get Apple's "has completed processing" email, then TestFlight offers the build.

## When something fails
| Where | Message | Fix |
|---|---|---|
| Secrets, version and notes | `ios-vX.Y.Z already has a release` | Bump `MARKETING_VERSION` in `Config/Base.xcconfig` |
| Secrets, version and notes | `give 'since' for the first release` | Run again with `since` |
| Archive / Export | `Cloud signing permission error` | The key's role isn't Admin: make a new Admin key (step 5) and replace `ASC_KEY_ID` and `ASC_KEY` |
| Archive | `No profiles for 'app.thingforge…'` or a capability error | Check the App IDs and their App Group from steps 1 and 2 |
| Upload | `The bundle version must be higher` | A build with that number exists already: run the workflow again (new run number) |
| Upload | `No suitable application records were found` | The app record from step 4 is missing or has another bundle ID |
| GitHub release and What to Test | Upload done, release failed | Re-run the failed job only (**Re-run failed jobs**); the build is already in TestFlight |

Each GitHub-hosted run starts on a clean Mac. The archive step may make a new **Apple Development** certificate with the key each time. The account's certificate list can then grow; revoke old `Created via API` development certificates now and then (Certificates, IDs & Profiles › Certificates). A self-hosted Mac reuses its own.

## A self-hosted Mac
Set the repository variable `APP_RUNNER` (Settings › Secrets and variables › Actions › **Variables**) to the runner's label. Every macOS job (App, App size, Update SlicerKit, Tester release) then runs there. `XCODE_VERSION` selects `/Applications/Xcode_<version>.app` when that folder exists; otherwise the Mac's selected Xcode is used. The job removes the key it wrote; Xcode keeps the signing certificate it made in that Mac's login keychain.
