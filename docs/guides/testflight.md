# TestFlight: setting up and running the upload

**Status:** the pipeline is in place; it waits for Alex's setup below, 2026-12-20 ([h3ckman/forge-ios#92](https://github.com/h3ckman/forge-ios/issues/92), forge plan step 6 in [`thingforge-brand-and-release.md`](https://github.com/h3ckman/forge/blob/main/docs/plans/thingforge-brand-and-release.md)).

The **Tester release** workflow ([`.github/workflows/release.yml`](../../.github/workflows/release.yml)) turns one click into a TestFlight build:
- it runs the app's full tests on a Mac first (forge D-70: a release tests before it publishes);
- it archives the Release configuration, signs it with an App Store Connect API key and uploads it;
- it creates the GitHub pre-release `ios-v<version>` with the notes (forge D-57);
- it sets the build's TestFlight "What to Test".

Only Alex runs it: shipping the app to anyone needs him (forge `AGENTS.md`). Until the four secrets exist, a run ends green after a few seconds and its summary lists the missing ones; nothing is built, uploaded or released.

**How to use this page:** work through parts A to F once, in order, ticking each box. Part G is what to do for every later build. The Apple pages are described as they looked in December 2026; if a button has moved, look for the same words.

## What the workflow does
| Job | Runner | What |
|---|---|---|
| Secrets, version and notes | `ubuntu-latest` | [`tools/testflight/preflight.sh`](../../tools/testflight/preflight.sh) checks the secrets and that `MARKETING_VERSION` has no `ios-v` release yet. It then assembles the notes since the last `ios-v` tag with forge's `tools/release/notes.py`: release notes, App Store "What's New" and TestFlight "What to Test" |
| Build and test (iOS Simulator, full) | `MAC_RUNNER` variable, else `xcode-27` | `apple.yml`'s test job, called by the release: the `Forge` plan with the Gallery's matrix, as the weekly run on `main` does. The upload waits for it; a failure stops the release before anything is uploaded |
| Archive, sign and upload | `xcode-27`, always | `apple.yml`'s `testflight` job, which runs only when `release.yml` calls it, with the four secrets passed to it by name, and only once you approve it: it runs in the `testflight` environment, whose required reviewer is you (part D, forge D-72). `xcodebuild archive` (Release, `generic/platform=iOS`, build number = the workflow's run number) with `-allowProvisioningUpdates` and the API key, so Xcode registers missing App IDs and makes or fetches certificates and profiles. Then `-exportArchive` with [`tools/testflight/ExportOptions.plist`](../../tools/testflight/ExportOptions.plist) (`app-store-connect`, automatic signing) and `xcrun altool --upload-app`. The key lives in the job's temp folder and is deleted at the end |
| GitHub release and What to Test | `ubuntu-latest` | `gh release create ios-v<version> --prerelease` with the notes, `whats-new.txt`, `what-to-test.txt`, and the build's dSYMs (`Thingforge-<version>-<build>-dSYMs.zip` and its UUID list, kept by the archive job), which [`tools/diagnostics/symbolicate.py`](../../tools/diagnostics/README.md) uses for problem reports ([`problem-reports.md`](../app/problem-reports.md)). [`tools/testflight/asc.py`](../../tools/testflight/asc.py) then waits (up to 35 minutes) for App Store Connect to process the build and sets its What to Test. If processing takes longer, the job warns and you paste `what-to-test.txt` from the release by hand |

The build number is `release.yml`'s run number, so it rises on every run (skipped runs included) and the file keeps its name: renaming it starts the count again at 1, and App Store Connect refuses a number it has seen (it was `tester-release.yml` before kit 1.4; that file never ran, so no build number was used before `release.yml`'s). One `ios-v` release per version: bump `MARKETING_VERSION` in `Config/Base.xcconfig` (in a PR) before the next tester build. Local builds are unaffected: they keep `Signing.local.xcconfig`'s team and prefix.

## Before you start
**You need:**
- the paid Apple Developer Program membership, active (enrolled 2026-12-11), and its Apple Account with two-factor authentication;
- your password manager, for the API key file;
- your iPhone (and iPad) with the **TestFlight** app from the App Store;
- for part D's terminal route: `gh`, signed in as `h3ckman`.

**About 45 minutes**, most of it in parts A and B. Apple sometimes takes a few minutes to show a newly registered ID in App Store Connect.

**Two rules:**
- **Sign in to the paid team only.** If the account switcher (top right on developer.apple.com, your name in App Store Connect) shows more than one team, pick the paid one every time. `app.thingforge` registered under the free Personal Team could never be moved to the paid one (forge D-58).
- **Don't make certificates or provisioning profiles by hand.** The workflow's automatic signing creates and renews them through the API key. Hand-made ones only confuse it.

## A. Developer account (developer.apple.com)
Open [developer.apple.com/account](https://developer.apple.com/account) and sign in.

### A1. Check the membership and copy the Team ID
1. In the sidebar (or the page's Membership card), open **Membership details**.
2. Check: **Program** is *Apple Developer Program*, with an expiry date a year away; **Entity type** is *Individual*.
3. Copy **Team ID**: ten letters and digits. Save it in your password manager entry "Thingforge CI" (you'll add the key there too). It becomes the `APPLE_TEAM_ID` secret.

- [ ] Team ID saved

### A2. Register the app group
1. Open **Certificates, IDs & Profiles** › **Identifiers**.
2. Click the blue **+** next to the *Identifiers* heading.
3. Choose **App Groups** → **Continue**.
4. Fill in:
   - **Description:** `Thingforge`
   - **Identifier:** `group.app.thingforge` (type it exactly; the `group.` prefix is required)
5. **Continue** → check the summary → **Register**.
6. Back in the list, use the type filter at the top right (it says *App IDs*) to switch to **App Groups**: `group.app.thingforge` is listed.

- [ ] `group.app.thingforge` registered

### A3. Register the app's App ID
1. **Identifiers** › **+** → **App IDs** → **Continue** → **App** → **Continue**.
2. Fill in:
   - **Description:** `Thingforge`
   - **Bundle ID:** **Explicit**, `app.thingforge`
3. Under **Capabilities**, tick:
   - **App Groups**
   - **Time Sensitive Notifications**

   Leave everything else off, iCloud included: the project defines `iCloud.app.thingforge` but doesn't use it yet. Ticking capabilities the app doesn't use makes signing fail.
4. **Continue** → **Register**.
5. Open the new `app.thingforge` row. Next to **App Groups** click **Configure** (or **Edit**):
   - tick `group.app.thingforge` → **Continue** → **Save**;
   - confirm **Modify App Capabilities** if asked.
6. Check the row: App Groups shows *Enabled* with one group.

- [ ] `app.thingforge` with App Groups (configured) and Time Sensitive Notifications

### A4. Register the extensions' App IDs
Same steps as A3, once per row. Only the share extension uses the app group; the others need no capabilities.

| Description | Bundle ID (Explicit) | Capabilities |
|---|---|---|
| `Thingforge Share` | `app.thingforge.share` | **App Groups**, configured with `group.app.thingforge` (step 5 of A3) |
| `Thingforge Widgets` | `app.thingforge.widgets` | none |
| `Thingforge Preview` | `app.thingforge.preview` | none |
| `Thingforge Thumbnail` | `app.thingforge.thumbnail` | none |

The workflow's `-allowProvisioningUpdates` would register these itself, but doing it here means the first run has nothing to create and any mistake shows now.

- [ ] Four extension IDs; the identifier list shows five `app.thingforge…` App IDs

## B. App Store Connect (appstoreconnect.apple.com)
Open [appstoreconnect.apple.com](https://appstoreconnect.apple.com) and sign in with the same Apple Account.

### B1. Agreements
1. On the home page, look for a banner about agreements. If there is one, click it and **Review** → **Agree** for the **Apple Developer Program License Agreement** (or *Free Apps* agreement).
2. Leave **Paid Apps** alone: Thingforge is free (D-38), and that agreement needs tax and bank details.
3. Check: **Business** (or **Agreements, Tax, and Banking**) lists the free-apps agreement as *Active*.

- [ ] Free-apps agreement active

### B2. The app record
1. **Apps** → the blue **+** next to the title → **New App**.
2. Fill in the form:

   | Field | Value | Note |
   |---|---|---|
   | Platforms | **iOS** only | iPad is included in iOS |
   | Name | `Thingforge: Make It Real` | Reserves the name in the store. If Apple says it's taken, stop and tell Claude |
   | Primary Language | **English (U.S.)** | |
   | Bundle ID | **Thingforge - app.thingforge** | From A3. If it's missing, wait ten minutes and reload |
   | SKU | `thingforge-ios` | Private, can never change |
   | User Access | **Full Access** | |

3. **Create**. The app's page opens on **Distribution** (or **App Store**), version 1.0 *Prepare for Submission*. Leave it: the listing is for the store submission, later.
4. Open **App Information** (under *General*) and check that **Bundle ID** is `app.thingforge`. Note the **Apple ID** (a number): it's handy for support, not needed here.

- [ ] App record "Thingforge: Make It Real", bundle ID `app.thingforge`

### B3. The API key
1. **Users and Access** → the **Integrations** tab → **App Store Connect API** in the sidebar → **Team Keys**.
2. The first time only, click **Request Access**, tick the terms and **Submit**. It's usually granted at once; reload the page.
3. Click **Generate API Key** (or the **+** next to *Active*).
4. Fill in:
   - **Name:** `Thingforge CI`
   - **Access:** **Admin**
5. **Generate**.

**Why Admin, not App Manager:** CI signs with Apple's cloud-managed distribution certificate. An API key can use it only with the Admin role; App Manager and Developer keys fail at the export with "Cloud signing permission error", and there is no checkbox to grant it to a key with a lower role ([Apple forums](https://developer.apple.com/forums/thread/698117)). The key only ever lives in your password manager and this repo's secrets.

6. In the new key's row, click **Download** (or **Download API Key**):
   - Apple allows this **once**. The file is `AuthKey_<KEYID>.p8` in Downloads.
   - Attach it to the "Thingforge CI" password manager entry right away.
7. Copy two values into the same entry:
   - **Key ID**, from the key's row (ten characters, also in the file name);
   - **Issuer ID**, shown above the keys table with a **Copy** button (a UUID).

- [ ] Admin key "Thingforge CI"; `.p8`, Key ID and Issuer ID in the password manager

### B4. TestFlight: your tester group
1. **Apps** › **Thingforge: Make It Real** → the **TestFlight** tab.
2. In the sidebar under **Internal Testing**, click **+** (*Create Group*):
   - **Name:** `Alex`
   - leave **Enable automatic distribution** ticked
   - **Create**.
3. In the group, **Testers** › **+** → tick yourself → **Add**. Internal testers must be App Store Connect users; as Account Holder you already are.
4. Optional, under **Test Information** in the sidebar: **Beta App Description** "Scan, design, slice and print", **Feedback Email** `support@thingforge.app`. Internal testing doesn't need them; external testing does (part F).

- [ ] Group "Alex" with you, automatic distribution on

## C. Things other sessions handle (check, don't do)
| Item | Where | Without it |
|---|---|---|
| `ITSAppUsesNonExemptEncryption = NO` in the app's `Info.plist` (plan step 6, store-readiness session) | `App/Info.plist` on `main` | The build stops at **Missing Compliance** in TestFlight until you answer once (part E5) |
| Privacy answers and the privacy policy URL (plan step 6) | App Store Connect › **App Privacy** | Fine for internal testing; needed before external testing |
| The Licenses screen with each engine's `NOTICE.md` ([`store/compliance.md`](../store/compliance.md)) | the app | Fine for you alone; needed before anyone else tests |

Check the first one from a terminal; it prints `false` once it's merged:

```bash
gh api repos/h3ckman/forge-ios/contents/App/Info.plist -H "Accept: application/vnd.github.raw" | plutil -extract ITSAppUsesNonExemptEncryption raw -
```

- [ ] Encryption key merged (or ready to answer by hand)

## D. GitHub secrets
Four repository secrets, named exactly as below.

| Name | Value |
|---|---|
| `ASC_KEY_ID` | Key ID (B3) |
| `ASC_ISSUER_ID` | Issuer ID (B3) |
| `ASC_KEY` | The whole `.p8` file, from `-----BEGIN PRIVATE KEY-----` to `-----END PRIVATE KEY-----` |
| `APPLE_TEAM_ID` | Team ID (A1) |

**In the browser:**
1. Open [forge-ios › Settings › Secrets and variables › Actions](https://github.com/h3ckman/forge-ios/settings/secrets/actions).
2. Stay on the **Secrets** tab, under **Repository secrets** (not *Environment secrets*).
3. For each row: **New repository secret** → **Name** → **Secret** → **Add secret**.
4. For `ASC_KEY`:
   - open the `.p8` in TextEdit (right-click › Open With);
   - select all, copy, paste. All the lines go in, both BEGIN and END included.

**Or in a terminal**, which reads the key straight from the file. Each of the last three asks for its value:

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

**Check:** this lists the four names (GitHub never shows the values):

```bash
gh secret list -R h3ckman/forge-ios
```

Then delete `AuthKey_….p8` from Downloads and empty the Bin: the password manager has the copy.

- [ ] Four secrets listed; `.p8` gone from Downloads

### D2. The TestFlight environment
The upload job (`environment: testflight` in `apple.yml`) waits for your approval in this environment, so no tester build goes out without you. **Done 2026-12-23:** you created it as `TestFlight`, with yourself as its required reviewer. GitHub ignores case here ("Environment names are not case sensitive", [Managing environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)), so that existing `TestFlight` environment is the one the job uses.

To check it, or to set it up again on a new repository, before any run names it (GitHub creates a missing environment itself, with no reviewer):
1. Open [forge-ios › Settings › Environments](https://github.com/h3ckman/forge-ios/settings/environments): `TestFlight` is listed. If it isn't, click **New environment**, name it `TestFlight` (any case matches) → **Configure environment**.
2. Under **Required reviewers**, you (`h3ckman`) are listed. If not, tick it, add yourself → **Save protection rules**.
3. Leave its secrets empty: the four secrets stay repository secrets.

- [x] `TestFlight` environment with you as its required reviewer

## E. The first build
### E1. Start the run
1. Open [forge-ios › Actions › Tester release](https://github.com/h3ckman/forge-ios/actions/workflows/release.yml).
2. Click **Run workflow** (right side) and fill in:
   - **Use workflow from:** `main`
   - **since:** `3223b4f`. That's the commit that set version 0.1.0 (D-57), so the notes cover every change since. Needed only this first time; later runs start from the last `ios-v` tag.
   - **intro:** optional, e.g. `The first Thingforge tester build.`
3. Click the green **Run workflow**. The run appears in the list within a few seconds; open it.

Or from a terminal:

```bash
gh workflow run release.yml -R h3ckman/forge-ios -f since=3223b4f -f intro="The first Thingforge tester build."
```

### E2. Follow the jobs
| Job | Takes | Done when |
|---|---|---|
| **Secrets, version and notes** | under a minute | The summary shows the release notes. If it says *TestFlight upload skipped*, a secret is missing: back to D |
| **Test and upload / Build and test (iOS Simulator, full)** | 45–55 min, plus any wait for a GitHub Mac | The app's full tests pass |
| **Test and upload / Archive, sign and upload** | waits for you, then 20–40 min (a GitHub Mac can also wait in the queue for a while) | When the tests pass, the run shows *Review deployments*: tick `testflight` → **Approve and deploy** (GitHub also emails you). The upload step then ends without errors and the summary says *Uploaded 0.1.0 (N)*; N is the build number |
| **GitHub release and What to Test** | 5–35 min | Prints *What to Test set on 0.1.0 (N)* |

Apple emails you when processing starts and when it's done ("has completed processing").

### E3. Check the GitHub release
[forge-ios › Releases](https://github.com/h3ckman/forge-ios/releases) shows **Thingforge 0.1.0 (N)**:
- marked *Pre-release*, tagged `ios-v0.1.0`;
- with `whats-new.txt` and `what-to-test.txt` attached.

The tag is the build's source for the AGPL ([`store/compliance.md`](../store/compliance.md)).

### E4. Check the build in App Store Connect
1. **Apps** › Thingforge › **TestFlight** › **iOS** builds: version **0.1.0**, build **N**.
2. Its status goes from *Processing* to *Ready to Test* (or *Testing*), or to *Missing Compliance* (E5).
3. Open the build. Its **Test Details** show the What to Test text, and the *Alex* group is listed under *Groups*.

### E5. Only if the build says Missing Compliance
1. Click **Manage** next to the warning.
2. *What type of encryption algorithms does your app implement?* → **None of the algorithms mentioned above**. The app only uses Apple's own HTTPS and Keychain.
3. **Save**. The build turns *Ready to Test* (store-readiness's `Info.plist` key makes this question go away for later builds).

### E6. Install it
1. On your iPhone, open the **TestFlight** app, or the invitation email.
2. Thingforge appears → **Install**.
3. It installs as its own app, beside the Xcode build with your `com.alexheck` prefix: different bundle IDs, separate data. Your printers and Claude key need adding again in the TestFlight build.
4. Same on the iPad.

- [ ] Running from TestFlight on iPhone and iPad

## F. Later: testers other than you
External testing (a public link or invited emails) needs Beta App Review and:
- the privacy policy URL, under **Test Information**;
- a Beta App Description and a Feedback Email (B4);
- the Licenses screen (C).

Each build goes through a short review before external testers get it. That step is Alex's decision (D-43), not part of this pipeline.

## G. Every later build
1. Merge a PR that bumps `MARKETING_VERSION` in `Config/Base.xcconfig` (0.1.0 → 0.1.1 for fixes, 0.2.0 for features; SemVer, D-57). Without a bump the run stops: *ios-v… already has a release*.
2. **Actions › Tester release › Run workflow** on `main`. Leave **since** empty; **intro** is optional.
3. Approve the upload when the run asks (E2), then E3, E4 and E6 as above. New builds reach your group automatically.

## When something fails
Open the failed job, then the red step; the error is near the end of its log.

| Where | Message | Fix |
|---|---|---|
| Secrets, version and notes | *TestFlight upload skipped* (green run) | A secret is missing or misnamed: compare `gh secret list` with part D |
| Secrets, version and notes | `ASC_KEY isn't a .p8 key` | Paste the whole file again, BEGIN and END lines included |
| Secrets, version and notes | `ios-vX.Y.Z already has a release` | Bump `MARKETING_VERSION` (part G) |
| Secrets, version and notes | `give 'since' for the first release` | Run again with `since=3223b4f` |
| Archive or Export | `Cloud signing permission error` | The key isn't Admin: make a new Admin key (B3), replace `ASC_KEY_ID` and `ASC_KEY`, revoke the old key |
| Archive or Export | `Authentication failed` / `401` | Key ID, Issuer ID and file don't belong together, or the key was revoked: check them against B3 |
| Archive | `No profiles for 'app.thingforge…'`, or a capability or entitlement error | Compare the App IDs with A3 and A4: App Groups configured on the app and the share extension, Time Sensitive Notifications on the app, nothing else |
| Archive | `No Account for Team` | `APPLE_TEAM_ID` isn't the paid team's ID (A1) |
| Build and test | a failing test or snapshot | Not signing: `main` doesn't pass its tests; fix that first (the weekly run on `main` shows the same) |
| Archive | errors in Swift code | Not signing: `main` doesn't build; the weekly run on `main` shows the same |
| Upload | `No suitable application records were found` | The app record (B2) is missing or has another bundle ID |
| Upload | `The bundle version must be higher` | That build number exists: run again (new run number) |
| Upload | `Invalid Provisioning Profile` or `Missing entitlement` | Same as the capability row above, then run again |
| GitHub release and What to Test | warning: *wasn't processed in time* | Paste `what-to-test.txt` from the release into the build's Test Details |
| GitHub release and What to Test | fails after a good upload | **Re-run failed jobs** on the run page; the build is already in TestFlight |
| App Store Connect email | *ITMS-90…* rejecting the build | Forward it to Claude: it names the problem (an icon, a plist key, a privacy string) |

## Housekeeping
- **Development certificates:** each GitHub-hosted run starts on a clean Mac, so the archive step may make a new **Apple Development** certificate through the key. About once a month, revoke old ones whose name ends *Created via API* in **Certificates, IDs & Profiles › Certificates**. Leave the **Distribution** (cloud managed) one alone.
- **Rotating the key:** generate a new Admin key (B3) and update `ASC_KEY_ID` and `ASC_KEY` (D). Run once, then revoke the old key in **Team Keys**. Do this straight away if the `.p8` could have leaked.
- **Membership:** the program renews yearly. If it lapses, uploads fail and TestFlight builds stop installing.

## Another Mac runner
The variable `MAC_RUNNER` (Settings › Secrets and variables › Actions › **Variables**) names the runner for the tests, App size and the SlicerKit pin; unset, they run on GitHub's `xcode-27` (forge D-72). `apple.yml` sends a pull request from a fork to `xcode-27`; but a fork's pull request runs the workflow as it edits it, so before setting the variable, turn on Settings › Actions › General › **Require approval for all external contributors** and read a fork's changed workflows before approving its run (forge D-72). The upload always runs on `xcode-27`, whatever the variable says, since it signs. Each job selects the Xcode whose version is `XCODE_VERSION` (27.2), wherever the runner installed it, and fails listing the Xcodes it found when none matches.
