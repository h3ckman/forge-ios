# Age rating answers

_Status: draft for Alex's approval, 2026-12-12 ([h3ckman/forge-ios#93](https://github.com/h3ckman/forge-ios/issues/93)). Entered by Alex in App Store Connect › App Information › Age Rating. Expected result: **4+**._

Apple's questionnaire (the 2025 version, with the in-app controls and capabilities questions) and the answers for this build:

| Question | Answer | Why |
|---|---|---|
| Cartoon or fantasy violence | None | |
| Realistic violence | None | |
| Prolonged graphic or sadistic realistic violence | None | |
| Profanity or crude humor | None | |
| Mature or suggestive themes | None | |
| Horror or fear themes | None | |
| Medical or treatment information | None | |
| Alcohol, tobacco or drug use or references | None | |
| Simulated gambling | None | |
| Sexual content or nudity | None | |
| Graphic sexual content and nudity | None | |
| Contests | None | |
| Gambling (real money) | No | |
| Loot boxes | No | |
| Unrestricted web access | **No** | The app has no browser. Links (source code, help) open in Safari, outside the app |
| User-generated content shared with others | **No** | Nothing is shared between users: no accounts, no feed, no uploads to us |
| Messaging or chat with other users | No | |
| Advertising | No | |
| Age assurance / parental controls in the app | No | |
| Health or wellness topics | No | |
| Made for Kids | **No** | A maker tool for adults and teens; not in the Kids category (that would bar the optional AI provider and links out) |

**The AI question.** The optional Claude provider generates text (part templates and their numbers, checked by the app) from the person's own requests; it isn't a chatbot open to any topic, its output fills part templates, and it needs the user's own Anthropic key. Apple's 2025 questionnaire doesn't have a separate AI item; if App Store Connect shows one when Alex fills this in, answer that AI is limited to generating part parameters and that unrestricted chat isn't offered.

**Revisit before:** Discover with catalogue models (third-party user-generated models are UGC and may need "Infrequent" for mature themes, plus reporting tools under guideline 1.2), any sharing between users, or an in-app browser.
