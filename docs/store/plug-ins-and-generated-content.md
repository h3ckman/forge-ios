# Plug-ins, downloaded code and AI-made content: Apple's rules for Thingforge

**Status:** Current · **Updated:** 2026-12-23 · Not legal advice: App Review decides case by case.

Thingforge makes things from words, photos and scripts: generators with parameters, SCAD files, and AI that fills in or writes either one. This page sets out what Apple's rules allow an iOS app to download, run and let people create, which rule covers each part of Thingforge, and what each rule asks of us. Read it before designing anything that runs code or content the app didn't ship with.

What we do with it is in forge [`docs/research/plugins-and-downloaded-code.md`](https://github.com/h3ckman/forge/blob/main/docs/research/plugins-and-downloaded-code.md). The precedent that prompted it, an App Store app whose plug-ins run downloaded JavaScript, is [`../reports/2026-12-23-paseo-plugins.md`](../reports/2026-12-23-paseo-plugins.md).

## The rules
Paraphrased; follow each link for Apple's exact words. Checked 2026-12-23 against the [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (last updated 2026-10-16) and the [Apple Developer Program License Agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/).

### What an app may download and run
- **[Guideline 2.5.2](https://developer.apple.com/app-store/review/guidelines/#2.5.2): no downloaded code that adds or changes features.** Apps must be self-contained and may not download, install or run code that introduces or changes their features. The one exception is educational apps that teach programming, whose code people can read and edit in full.
- **[License agreement 3.3.1(B)](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/#b331): interpreted code is allowed, within limits.** Executable code may not be downloaded, but interpreted code may, as long as it:
  - doesn't change the app's primary purpose with features inconsistent with what the app was submitted and advertised as;
  - doesn't bypass code signing, the sandbox or other OS security;
  - for App Store apps, doesn't turn the app into a store or storefront for other apps.
- **License agreement 3.3.1(C):** an app may not unlock its features through anything but the App Store, Custom App Distribution or TestFlight, except with Apple's approval or in-app purchase.
- **[Guideline 2.5.19](https://developer.apple.com/app-store/review/guidelines/#2.5.19) (new, 2026-10-16): no hidden, dormant or undocumented features,** including features hidden by obfuscation.

### Mini apps and plug-ins: guideline 4.7
**[4.7](https://developer.apple.com/app-store/review/guidelines/#4.7)** lets apps offer software that isn't in their binary: HTML5 and JavaScript mini apps and mini games, streaming games, chatbots and plug-ins. The developer answers for all of it, and it must follow every guideline plus five more rules:

| Rule | What it asks |
| --- | --- |
| [4.7.1](https://developer.apple.com/app-store/review/guidelines/#4.7.1) | The software follows the privacy rules ([5.1](https://developer.apple.com/app-store/review/guidelines/#5.1.2)), offers filtering, reporting with timely responses, and blocking of abusive users, and sells digital goods only through in-app purchase ([3.1](https://developer.apple.com/app-store/review/guidelines/#3.1.1)) |
| [4.7.2](https://developer.apple.com/app-store/review/guidelines/#4.7.2) | The app doesn't extend or expose native platform APIs to the software without Apple's permission |
| [4.7.3](https://developer.apple.com/app-store/review/guidelines/#4.7.3) | The app doesn't share data or privacy permissions with any one piece of software without the person's explicit consent each time |
| [4.7.4](https://developer.apple.com/app-store/review/guidelines/#4.7.4) | The app provides an index of the software and its metadata, with universal links to all of it |
| [4.7.5](https://developer.apple.com/app-store/review/guidelines/#4.7.5) | The app lets people identify software above its age rating, and restricts it by declared or verified age |

**How the rule grew:**
- [2024-01-25](https://developer.apple.com/news/?id=7j1f99yf): 4.7's requirements for mini apps, mini games, streaming games, chatbots and plug-ins.
- [2025-11-13](https://developer.apple.com/news/?id=ey6d8onl): HTML5 and JavaScript mini apps brought into its scope, and 4.7.2 and 4.7.5 clarified.
- The same day, the [Mini Apps Partner Program](https://developer.apple.com/news/?id=xcz1s7cz) ([program page](https://developer.apple.com/programs/mini-apps-partner/)): a reduced commission on qualifying mini-app purchases, for host apps that adopt Apple's Declared Age Range and Advanced Commerce APIs. Its eligibility details weren't read from Apple's own page.

### What people make: guidelines 1.2 and 1.2.1
- **[1.2, user-generated content](https://developer.apple.com/app-store/review/guidelines/#1.2),** names AI content creation apps alongside social and user-content platforms. Such apps need a way to filter objectionable material, to report content with timely responses, to block abusive users, and published contact information.
- **[1.2.1, creator content](https://developer.apple.com/app-store/review/guidelines/#1.2.1):** apps may give non-developers tools to author, share and sell experiences inside the app. Those experiences add content to the app's structured experiences and don't change its core features, so App Review treats them as content, not apps. Creator apps must let people identify content above the app's age rating and restrict it by age (1.2.1(a)).

### Related
- **[3.1.1](https://developer.apple.com/app-store/review/guidelines/#3.1.1), in-app purchase:** unlocking features or content (subscriptions, premium content, a full version) uses in-app purchase; license keys, QR codes and similar mechanisms may not unlock anything.
- **[5.1.2(i)](https://developer.apple.com/app-store/review/guidelines/#5.1.2):** an app must say where personal data is shared with third parties, **including third-party AI**, and get explicit permission first.
- **[4.2.6](https://developer.apple.com/app-store/review/guidelines/#4.2.6):** apps made by an app-generation service are rejected unless the content's owner submits them. That isn't us; it marks the line between generating content and generating apps.

## What it means for Thingforge
**Thingforge is an AI content creation app in 1.2's sense:** people make printable things, by hand, from templates, or with AI. What they make is content, and so is the program that makes it, as long as it adds content to Thingforge's own experiences (a part, with its parameters, on the plate) without adding features to the app.

| Part of Thingforge | What it is to Apple | The rules | What we must do |
| --- | --- | --- | --- |
| Built-in generators (Sampo3D's Rust, in the app) | Part of the app | None beyond review | Nothing new |
| A generator's parameters and its saved recipe | Content (data) | None | Nothing new |
| SCAD files people open, including AI-written ones | Interpreted code that makes content, in our own SCAD engine | License 3.3.1(B); 1.2 when shared | Keep scripts to making geometry: no network, files or device access from inside a script |
| AI-written generators (a script plus a parameter manifest, made from a sentence) | AI-made content | 1.2; 5.1.2(i) when a cloud model is used | On the device by default (D-24); ask before sending anything to a cloud AI |
| A shared catalog of people's generators | Creator content | 1.2.1, 1.2, 1.2.1(a); 3.1.1 for anything sold | Filtering, reporting, blocking and contact details; an age gate; in-app purchase for paid items. Generators aren't apps, so it isn't a store for other apps |
| Plug-ins on a person's own hub or Mac, whose screens the app draws | Plug-ins (4.7) if they run in the app; content if the app only renders data | 4.7.1–4.7.5 | Below |
| Downloaded AI models (Core ML packs) | Data the app's own code runs | None beyond review | Nothing new |

**If in-app plug-ins ever come,** the app must:
- draw them only inside frames it owns, with its own components;
- expose no native API to them (4.7.2);
- ask before sharing any data or permission with one (4.7.3);
- list every plug-in with a universal link (4.7.4);
- age-gate them (4.7.5);
- hide nothing (2.5.19);
- describe all of it in the App Review notes ([`app-review.md`](app-review.md)).

## Open questions
- **4.7.4's index for user-hosted plug-ins:** the rule asks for an index of all the software with universal links, which is awkward for plug-ins that live on a person's own server. How Paseo meets it isn't public.
- **WebAssembly isn't named:** 4.7 names HTML5 and JavaScript, and the license allows interpreted code. Running downloaded WebAssembly would be a gray area; SCAD in our own engine isn't.
- **App Review decides case by case,** and these rules change, last on 2026-10-16. Re-check this page before submitting anything that relies on it, and update its date.
