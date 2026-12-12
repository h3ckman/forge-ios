# App Store privacy label: answers and reasoning

_Status: draft for Alex's approval, 2026-12-12 ([h3ckman/forge-ios#93](https://github.com/h3ckman/forge-ios/issues/93)). Entered by Alex in App Store Connect › App Privacy. Checked against Apple's "App privacy details on the App Store" (developer.apple.com/app-store/app-privacy-details/). Not legal advice._

## The answer: **Data Not Collected**

In App Store Connect › App Privacy › Get Started, answer **"No, we do not collect data from this app."** The label then reads *Data Not Collected*.

Also set:
- **Privacy Policy URL:** `https://thingforge.app/privacy` (the page in [`privacy/index.html`](privacy/index.html); it must be live before submission and before external TestFlight testing).
- **User Privacy Choices URL:** leave empty (there's nothing to choose about data we don't collect).

## Why, against Apple's definitions

Apple: *"Collect" refers to transmitting data off the device in a way that allows you and/or your third-party partners to access it for a period longer than what is necessary to service the transmitted request in real time.* "You" is the developer; "third-party partners" are analytics tools, ad networks, SDKs and other services whose code or servers we integrate.

| Data flow | Leaves the device? | Collected by us or a partner? | Why it isn't "collection" |
|---|---|---|---|
| Projects, models, scans, photos, slicing | No | No | All processing is on device (Object Capture, slicing, measuring) |
| Printer status, G-code, commands | Yes, to the person's own printer | No | The printer is the user's own device; we have no access. Apple: data sent to a device or service the user controls for the app's function isn't collected by the developer |
| Printer discovery (Bonjour) | Local network only | No | Local queries; nothing reaches us |
| Claude provider | Yes, to Anthropic, only after the user opts in with **their own** API key | Not by us; Anthropic isn't our partner here | We don't integrate an Anthropic SDK on our account, don't hold a key, and never receive or have access to the requests. The user contracts with Anthropic directly and their key and terms apply. Apple's optional-disclosure criteria also cover data that's not used for tracking, not for advertising, collected only in infrequent cases that are optional and **clearly disclosed in the app's interface** at the point of use, where the user affirmatively chooses to provide it; Settings › AI › Claude says requests go "straight to Anthropic with your key". We take the stricter reading (it's the user's own account, not our collection), and either way it needs no label entry |
| On-device model download | Yes, an HTTPS file download from GitHub Releases | No | A plain download; we get no data back. GitHub's own logs aren't ours to access |
| Shared links (share extension) | Yes, a download from the link's site | No | The user chose the site; nothing comes to us |
| iCloud Drive projects folder | Through iOS | No | Apple's iCloud, under the user's account; Apple: data processed by Apple under the user's own iCloud isn't collected by the developer |
| Crash reports and App Store analytics shared with developers | Through Apple, if the user opts in in iOS Settings | Apple's, shown to us in aggregate/de-identified | Apple's own data collection, which Apple says developers don't disclose |
| Problem reports (MetricKit crashes, hangs, daily metrics; forge D-60) | Only when the person sends one, by Mail or the share sheet, each time | No collection by default; a sent report reaches us because the person chose to send it | Kept on the device (Settings › Help › Problem reports, 30 days or 10 MB); nothing is sent automatically or in the background. Apple's optional-disclosure rule covers data that is infrequent, not part of the app's main function, optional, user-initiated each time and clearly disclosed: the report screen shows everything that goes before Send. If reports ever go out automatically, or through a service of ours, the label must list *Diagnostics › Crash Data / Performance Data* |
| Tips, settings, printer names and addresses, API keys | No (Keychain and app defaults) | No | Stays on the device |

There are no third-party analytics, advertising, attribution or crash-reporting SDKs in the app (checked 2026-12-12: no such packages in `Forge.xcodeproj` or `Packages/`; the only network clients are PrinterKit's connectors, ForgeAI's `AnthropicProvider`, ForgeLocalModel's download and the share extension).

## Tracking

**No tracking.** The app doesn't link data with third-party data for advertising and doesn't share data with data brokers, so it needs no App Tracking Transparency prompt and no `NSUserTrackingUsageDescription`.

## Privacy manifest

`App/Sources/PrivacyInfo.xcprivacy` says the same: no tracking, no collected data types, and the "required reason" APIs the app uses: `UserDefaults` (`CA92.1`, the app's own settings) and file timestamps (`C617.1` the app's own containers, `3B52.1` files the person chose, `DDA9.1` dates shown to the person in Projects). App Store Connect checks it at upload and emails ITMS-91053 if a reason is missing; add the reason it names here and in the manifest. The app extensions use none of these APIs today.

## When this must be revisited

Discover (forge-ios#107) keeps the label as it is: the Featured list ships in the app, Saved stays on the device, and card pictures and downloads are plain requests to each model's own source (NASA's GitHub repository today) with no identifier of ours. Change the label before shipping any of these: a hub or relay that receives data (forge D-05, D-13 push updates), crash reporting or analytics of our own, Discover fetching from a catalogue server with any identifier, accounts, or a cloud AI provider that uses a Thingforge key instead of the user's own.
