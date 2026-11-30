# Rounds by StatLab (Rounds Companion)

**An offline-first golf round companion for iPhone and Chrome.** Say or type a
shot ("seven iron, pushed it right into the bunker") and an on-device model
turns it into a structured shot record, with no signal needed. Your rounds stay
on your phone. Back home, open the round in **Rounds Review on Chrome** (Gemini
Nano in the browser) or run the cloud debrief—every AI result on both platforms
is labelled with where it actually ran.

Built for **#BuildHybridAI 2026** with **Firebase AI Logic hybrid inference**:
Apple's on-device Foundation Models first, Gemini in the cloud when the job
needs it, and every AI result labelled with where it actually ran.

## The problem

Golf apps fail exactly where they are used. Courses have dead zones, your
hands are full, and a round's data is personal. A logger that needs a
connection to understand "8 iron, short and right" does not work on the 14th
tee. Rounds runs the on-course work on the phone (logging, the caddie read,
GPS distances) and saves the cloud for what the cloud does better: reading a
photo and writing a long debrief of the whole round.

## What it does

| Feature | Where it runs | How |
|---|---|---|
| **Voice logging**: speak the shot, hands-free | On-device (Apple Speech) | Recognition is forced on-device (`requiresOnDeviceRecognition`), so it works in Airplane Mode |
| **Siri**: "Log a shot in Rounds" | App Intent → **prefer on-device** (hybrid) | Siri asks for the shot; it goes through the same parser and model merge, is saved to the hole in play, and Siri reads back where the AI ran |
| **Shot structuring**: words or shorthand → `{club, yards, direction, outcome, lie, notes}` | **Prefer on-device** (Firebase AI Logic hybrid) | The model rewrites the words as shorthand; a deterministic parser checks it (see Guardrails) |
| **In-round caddie**: today's miss pattern in two sentences | **Prefer on-device** (hybrid) | Stats computed in code; the model only phrases them |
| **Ask your caddie**: "what club from 150?", offline | **Prefer on-device** (hybrid), **streamed** | The answer appears as the on-device model writes it (`streamResponse`); grounded in the round's computed facts and your own club distances |
| **Club for a distance** | On-device, plain code | The median of your own logged distances per club |
| **Scorecard photo → pars and every set of tees with yardages** | **Cloud, by capability** (same hybrid session) | Apple's on-device model takes text only, so the SDK falls back to Gemini and the badge flips to Cloud. You pick your tees; the course is saved on the phone for next time |
| **Post-round debrief** | **Prefer cloud** (hybrid, Gemini first) | Whole round, longer writing; with no signal it falls back to the on-device model instead of failing |
| **GPS-measured shot distance** | On-device (Core Location) | Shown beside your own number, with its ± error |
| **Satellite shot map** | Apple MapKit (no API key) | Each hole's shots as numbered pins from the recorded GPS positions; imagery needs signal |
| **Round stats**: score, fairways, greens in regulation, putts, penalties, misses by direction | On-device, plain code | No model involved |
| **"Where the AI ran" scoreboard** | On-device, plain code | Shots per source (On-device / Cloud / Words only), average latency, and how many were logged without signal |

Every AI result shows an **On-device / Cloud** badge, the model name and the
latency, all taken from the SDK's own report (`rawResponse.modelVersion`),
never guessed. A shot saved without any model answer is marked **Words only**.

## Rounds Review: the Chrome companion (web)

**Live: <https://statlab-rounds-companion.web.app>**

Back home, tap **Copy link for Chrome** (or **Share**) on the iPhone round
summary and open it in Rounds Review in Chrome—the round loads directly from the
`#r=` URL fragment without touching a server. The same hybrid idea runs on the
second platform: **Gemini Nano in Chrome** first, Gemini in the cloud when the
browser has no on-device model.

| Feature | Where it runs | How |
|---|---|---|
| Round dashboard: score, fairways, greens, putts, hole-by-hole shots, **Club for a distance** | In the page, plain code | Read from the stats and shots the phone shared; club medians match `ClubBook` |
| **Debrief** and **Ask about this round** | **Any of the four modes** (default prefer on-device) | `getGenerativeModel(ai, { mode: InferenceMode.PREFER_ON_DEVICE, inCloudParams: { model: "gemini-3.5-flash-lite" } })`; `initializeDeviceModel()` runs on the first click |
| On-device / Cloud badge, latency, "Where the AI ran" | In the page | From the SDK's own `response.inferenceSource` (`on_device` / `in_cloud`) |
| Number guard | In the page, plain code | An answer with a number the app didn't compute is discarded and reports the blocked number(s) (same rule as RoundsKit) |
| App Check | reCAPTCHA Enterprise | Enforced for Firebase AI Logic; every request is attested |

Code: [`web/public/app.js`](web/public/app.js) (Firebase AI Logic calls),
[`web/public/round.js`](web/public/round.js) (parsing, prompts, number guard),
tests in [`web/test`](web/test) (`node --test web/test/round.test.mjs`).
On-device inference needs desktop Chrome 139+ with Gemini Nano enabled
(`chrome://flags/#prompt-api-for-gemini-nano`); any other browser gets the
cloud fallback, and the badge says so. To run it yourself, copy
`web/public/firebase-config.example.js` to `firebase-config.js` with your own
web app's config, then serve `web/public` (for example `npx http-server web/public`).

## How Firebase AI Logic is used

```mermaid
flowchart LR
    subgraph Phone["iPhone: works with no signal"]
        Voice["Voice (Apple Speech, on-device)"] --> Words["Golfer's words"]
        Words --> Parser["Shorthand parser (code)"]
        Words --> Hybrid1{"Prefer on-device"}
        Hybrid1 -->|Apple Intelligence ready| Nano["Apple Foundation Models"]
        Nano --> Check["Parser + plausibility check"]
        Parser --> Merge["Shot record: your words win"]
        Check --> Merge
        Merge --> Stats["Round stats (code)"]
        Stats --> Caddie{"Caddie: prefer on-device"}
        Caddie --> Guard["Number guard"]
    end
    subgraph Cloud["Gemini through Firebase AI Logic (App Check)"]
        Gemini["gemini-3.5-flash-lite"]
    end
    Hybrid1 -.->|unavailable| Gemini
    Photo["Scorecard photo"] --> Hybrid2{"Prefer on-device"}
    Hybrid2 -.->|on-device takes text only| Gemini
    Stats --> Debrief{"Debrief: prefer cloud"}
    Debrief -->|signal| Gemini
    Debrief -.->|no signal| Nano
    Gemini --> Guard
```

Every arrow into a model is a Firebase AI Logic session; the badge on each
result comes from the SDK's report of which model answered.

All model calls go through [`ios/RoundsCompanion/AI/HybridText.swift`](ios/RoundsCompanion/AI/HybridText.swift).
Each call opens a fresh session, because the SDK only falls back from
on-device to cloud while the on-device session has no history:

```swift
let ai = FirebaseAI.firebaseAI(backend: .googleAI())             // Gemini Developer API
let systemModel = FirebaseAI.SystemLanguageModel.default          // Apple Foundation Models
let cloudModel = ai.geminiModel(name: "gemini-3.5-flash-lite")
let session = ai.generativeModelSession(
    model: HybridModel(primary: systemModel, secondary: cloudModel),   // prefer on-device
    instructions: instructions
)
let response = try await session.respond(to: prompt)             // or (to: image, prompt)
let ranOnDevice = response.rawResponse.modelVersion == systemModel._modelName
```

- **Shot logging**: [`AI/ShotLogger.swift`](ios/RoundsCompanion/AI/ShotLogger.swift)
- **Caddie read and Ask your caddie** (streamed): [`Rounds/CaddieCard.swift`](ios/RoundsCompanion/Rounds/CaddieCard.swift), `HybridText.stream`
- **Siri**: [`AI/LogShotIntent.swift`](ios/RoundsCompanion/AI/LogShotIntent.swift) (App Intent + App Shortcut, same hybrid shot path)
- **Scorecard photo** (routing by capability): [`Rounds/NewRoundView.swift`](ios/RoundsCompanion/Rounds/NewRoundView.swift).
  We read the SDK source to confirm the behaviour: a non-text prompt part
  makes the on-device session throw `unsupportedPromptContent`
  (`FirebaseAI/Sources/Types/Public/Part.swift`), and `HybridModelSession`
  retries on the secondary model.
- **Debrief** (prefer cloud): [`Rounds/SummaryView.swift`](ios/RoundsCompanion/Rounds/SummaryView.swift)
- **App Check**: App Attest in Release and TestFlight builds, the debug
  provider in Debug builds ([`RoundsCompanionApp.swift`](ios/RoundsCompanion/RoundsCompanionApp.swift)).
- **Diagnostics screen**: one hybrid call with its badge, `modelVersion` and
  latency, plus the on-device model's availability (Apple Intelligence off,
  model downloading, device not eligible).

### Inference modes

The app uses all four Firebase AI Logic inference modes, each for a reason,
and the Diagnostics screen runs any of them on demand:

| Mode | Session | Used for |
|---|---|---|
| **Prefer on-device** | `HybridModel(primary: systemModel, secondary: cloudModel)` | Shot structuring, the caddie read and questions, the scorecard photo (falls back to the cloud by capability) |
| **Prefer cloud** | `HybridModel(primary: cloudModel, secondary: systemModel)` | The post-round debrief: Gemini with signal, on-device without |
| **Only on-device** | `generativeModelSession(model: systemModel)` | Diagnostics: proves Apple Intelligence is ready |
| **Only cloud** | `generativeModelSession(model: cloudModel)` | Diagnostics: proves Gemini and App Check work |

Each result records its mode, the SDK-reported `modelVersion`, the latency and,
when the model reports it, the token count from `usageMetadata`.

**Why firebase-ios-sdk is pinned to 12.19.3.** Hybrid inference
(`HybridModel`, `SystemLanguageModel`, `GenerativeModelSession`) shipped in
12.13.0 and was **removed in 13.0.0** (see the SDK's `FirebaseAI/CHANGELOG.md`).
12.19.3 is the last release with it, and the only one that gives the SDK's
own report of which model answered.

## Guardrails: the AI never makes up your round

The models describe and translate; they never decide a fact.

- **The golfer's words win.** A deterministic shorthand parser
  ([`ShotParser`](ios/RoundsKit/Sources/RoundsKit/ShotParser.swift)) reads what
  you said. The model's shorthand rewrite must itself pass the parser and a
  plausibility check, and it may only fill fields your words left empty
  ([`ShotMerge`](ios/RoundsKit/Sources/RoundsKit/ShotMerge.swift)). If the model
  fails or is unavailable, the shot is saved from your words alone.
- **Stats are computed in code** ([`RoundStats`](ios/RoundsKit/Sources/RoundsKit/RoundStats.swift)).
  The caddie (read and questions) and the debrief receive a facts sheet, and
  **an answer containing any number that is not in the facts is discarded** ([`CaddieFacts`](ios/RoundsKit/Sources/RoundsKit/CaddieFacts.swift)).
  No strokes-gained or benchmark figures.
- **The scorecard read is validated** ([`ScorecardReader`](ios/RoundsKit/Sources/RoundsKit/ScorecardReader.swift)):
  only 9 or 18 pars of 3 to 6 and yardages of 50 to 700, totals dropped, a tee
  set kept only if it has one yardage per hole, and unreadable holes flagged for
  you to check before the round starts.
- **GPS distances show their error** ([`ShotMeasure`](ios/RoundsKit/Sources/RoundsKit/ShotMeasure.swift))
  and are never stored as the shot's distance.
- **Club suggestions are plain math** ([`ClubBook`](ios/RoundsKit/Sources/RoundsKit/ClubBook.swift)):
  the median of your own logged distances, no benchmarks.
- **70 unit tests** cover all of this (`60` Swift tests in [`ios/RoundsKit`](ios/RoundsKit) run in CI on every push via `swift test`, plus `10` JS tests in [`web/test`](web/test) via `node --test`).

## Try it

**Test build.** The Devpost submission says how to get the TestFlight build.
The app needs an iPhone that supports Apple Intelligence (iPhone 15 Pro or
newer), with Apple Intelligence turned on.

**A two-minute test:**

1. Open **Diagnostics** and tap **Run hybrid call**: the badge says
   **On-device** and `modelVersion` is `apple-foundation-models-system-language-model`.
2. **Start a round.** Tap **Read pars from a scorecard photo** and pick a photo
   of a scorecard: the pars and tees fill in and the badge says **Cloud**. Pick
   your tees; the course is saved for your next round.
3. On hole 1, tap the mic and say "driver two fifty down the middle". Then type
   `7i 150 right bunker`. Each shot shows its badge and latency.
4. Turn on **Airplane Mode** and log more shots: they still say **On-device**.
   Tap **Get a read** on the caddie card, or ask it "what club from 150?":
   it works offline too.
5. Open **Round summary**: **Where the AI ran** counts the shots per source.
   Tap **Write the debrief**: Cloud with signal; in Airplane Mode it falls back
   to On-device.

**Build from source** (needs a Mac with Xcode 27 and your own Firebase project):

1. In a Firebase project, enable AI Logic with the **Gemini Developer API**, add
   an iOS app, and download `GoogleService-Info.plist` into
   `ios/RoundsCompanion/` (see the `.example` next to it). Never commit it.
2. Change `PRODUCT_BUNDLE_IDENTIFIER` in [`ios/project.yml`](ios/project.yml)
   to your own bundle ID.
3. `brew install xcodegen`, then `cd ios && xcodegen generate`, and open
   `RoundsCompanion.xcodeproj`.
4. Run the Debug build on your iPhone. The App Check debug provider prints a
   debug token in the Xcode console; register it in the Firebase console under
   App Check → Apps → Manage debug tokens.

CI ([`.github/workflows/ios.yml`](.github/workflows/ios.yml)) runs the tests,
compiles without signing, then signs and uploads to TestFlight. Details are in
[docs/SETUP.md](docs/SETUP.md).

## Repository layout

- [`ios/RoundsKit`](ios/RoundsKit): the pure, tested logic (shot records,
  parser, parser and model merge, round stats, caddie and debrief facts,
  scorecard reading, GPS measurement).
- [`ios/RoundsCompanion`](ios/RoundsCompanion): the SwiftUI app. Rounds are
  stored with SwiftData on the device, the hybrid calls live in `AI/`, and the
  screens in `Rounds/`.
- [`web/public`](web/public): Rounds Review, the Chrome companion (plain
  HTML, CSS and JavaScript modules, no build step), deployed with Firebase
  Hosting ([`firebase.json`](firebase.json)).
- [`docs/PLAN.md`](docs/PLAN.md): routing decisions and scope.
  [`docs/PRIVACY.md`](docs/PRIVACY.md): privacy policy.

## Built during the contest

Everything in this repository was written from scratch between
**November 23 and November 30, 2026**, for #BuildHybridAI. No code, assets or
course data come from earlier projects. The commit history shows the order:

1. Hybrid probe app, CI and TestFlight pipeline. The on-device path was
   confirmed on a real iPhone, including in Airplane Mode, on the first day.
2. RoundsKit: shorthand parser, round stats and tests.
3. Round flow: rounds, holes, hybrid shot logging, the caddie and the summary.
4. Hands-free voice logging with on-device speech recognition.
5. GPS-measured shot distances.
6. Scorecard photo with routing by capability.
7. Cloud post-round debrief.
8. Club suggestions, Ask your caddie (streamed), the "Where the AI ran"
   scoreboard, all four inference modes, live "No signal" banner, Siri App
   Intent ("Log a shot in Rounds"), and MapKit satellite shot map.
9. Rounds Review in Chrome: multi-platform web companion with Gemini Nano
   hybrid inference, App Check (reCAPTCHA Enterprise), 1-tap `#r=` link handoff
   from iOS, hole-by-hole shot details, and club yardage lookup.

Rounds Companion is part of the StatLab family of apps from Luh Labs LLC and
will later link into StatLab Sports Network. All code in this repo was written
during #BuildHybridAI 2026; none of it comes from other StatLab projects.

## Third-party code and tools

- [firebase-ios-sdk](https://github.com/firebase/firebase-ios-sdk) 12.19.3
  (Apache 2.0): Firebase AI Logic, App Check and Core, pulled by Swift Package
  Manager.
- [Firebase JS SDK](https://github.com/firebase/firebase-js-sdk) 13.4.0
  (Apache 2.0): `firebase/app`, `firebase/app-check` and `firebase/ai`, loaded
  as ES modules from Google's CDN by the web companion.
- Apple frameworks: SwiftUI, SwiftData, MapKit, AppIntents, Speech, AVFAudio,
  Core Location, PhotosUI, and Foundation Models (through Firebase AI Logic).
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (MIT): generates the Xcode
  project from `ios/project.yml`. Not shipped in the app.
- [xcbeautify](https://github.com/cpisciotta/xcbeautify) (MIT): formats CI
  build logs; preinstalled on the GitHub runner. Not shipped in the app.

The app icon is original, drawn by `tools/make_icon.py`. It follows the style
of the StatLab Sports Network dark-mode icon (neon purple angular shapes on
black, red/amber/green bars, a mint trend arrow) so the two read as one
family, but the Rounds mark is its own: a neon putting green with a cup, a
pin whose pennant is the three bars, and a golf ball the trend arrow rises from.
Every shape is drawn in that script; no StatLab logo file, image or font is
included.

## License

Copyright 2026 Luh Labs LLC. Licensed under Apache 2.0; see [LICENSE](LICENSE).
