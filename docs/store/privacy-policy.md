# Thingforge privacy policy

_Status: draft for Alex's approval, 2026-12-12 ([h3ckman/forge-ios#93](https://github.com/h3ckman/forge-ios/issues/93)). The page for `thingforge.app/privacy` is [`privacy/index.html`](privacy/index.html), the same words; change both together. Not published. Not legal advice._

**Effective:** the day it's published · **Applies to:** Thingforge for iPhone and iPad

## The short version

Thingforge collects nothing. There's no account, no analytics, no advertising and no tracking. Your models, scans, projects and printer details stay on your device, in your iCloud Drive if you put them there, and on your own printer. We, the people who make Thingforge, never receive any of it.

Nothing you make leaves your device unless you send it somewhere yourself: to your printer, to Claude if you turn it on with your own key, or to iCloud Drive if your projects folder is there. Each of these talks straight to the place you chose.

## What stays on your device

- **Models, scans, photos and projects.** Thingforge reads and writes the projects folder you choose (or its own folder on your device). Object Capture, photogrammetry, measuring and slicing run on the device.
- **Printers.** The addresses and names of the printers you add, and any OctoPrint API keys, stay on the device; keys are kept in the iOS Keychain.
- **On-device AI.** Apple's on-device model and Thingforge's own model run on the device. Nothing you ask them is sent anywhere.
- **Tips and settings.** Which tips you've seen and your settings stay on the device.

## When Thingforge uses the network, and why

| What | When | Goes to | What's sent |
|---|---|---|---|
| Your printer | When you add a printer or open the Printer tab | Your own printer (Klipper/Moonraker or OctoPrint), on your network or the address you entered | What a printer app needs: status requests, the G-code you send, commands you give |
| Finding printers | When you search for printers | Your local network (Bonjour) | A standard local network query; iOS asks for your permission first |
| Claude (optional) | Only after you choose Claude in Settings › AI and add your own Anthropic API key | Anthropic's API, directly from your device | The request for the feature you use (for example the description and numbers of a part you're making) and your key. It's billed to your Anthropic account and covered by Anthropic's terms and privacy policy. Thingforge never sees your key or what you send |
| Thingforge's on-device model (optional) | Only when you choose to download it | GitHub, which hosts our release files | A normal file download; GitHub's privacy statement applies. After that the model runs offline |
| Links you share to Thingforge | When you share a link to a model file from another app | The website the link points to | A normal download of that file |
| iCloud Drive | If your projects folder is in iCloud Drive | Apple, through iOS | Handled by iOS and your iCloud account, as for any file in iCloud Drive |

Thingforge has no servers that receive your data. These connections go from your device to the place in the table and nowhere else.

## What we don't do

- No accounts or sign-in.
- No analytics, crash reporting or telemetry sent to us or anyone else. (If you choose to share crash reports with developers in iOS Settings, Apple shares them with us under Apple's terms; they contain no content from the app.)
- Problem reports stay on your device. When iOS tells Thingforge that it quit unexpectedly or stopped responding, the report is kept on your device for up to 30 days, in Settings › Help › Problem reports, and is never sent by itself. If you choose to send one (by email, or anywhere the share sheet offers), it holds what iOS reported, the app's version, your device model and iOS version, and which screen was open; never your files, projects, printers or anything you typed. You see the whole report before you send it.
- No advertising, no tracking across apps or websites, no data brokers, no selling or sharing of data.

## Children

Thingforge doesn't collect personal information from anyone, children included.

## Demo mode

Settings has a demo mode with sample projects and a simulated printer, for trying the app without a printer. It's made on your device and sends nothing anywhere.

## Changes

If this policy changes, the new version is posted here with a new effective date, and the app's release notes say so. Because we don't collect data, a change can't apply to anything we already hold: we hold nothing.

## Contact

Questions: [support@thingforge.app](mailto:support@thingforge.app). Thingforge is open source; the code that does everything described here is at [github.com/h3ckman/forge-ios](https://github.com/h3ckman/forge-ios).
