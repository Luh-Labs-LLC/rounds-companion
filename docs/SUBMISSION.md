# #BuildHybridAI 2026 submission: Rounds by StatLab

Paste-ready text for the Devpost form, the demo-video script, and the
testing instructions. Nothing personal goes in this file (the repo is public):
add contact details and the TestFlight link in the Devpost form directly.

## Devpost form

**Project name:** Rounds by StatLab

**Elevator pitch (one line):** An offline-first golf companion: speak your
shot, and an on-device model logs it with no signal. Gemini in the cloud reads
your scorecard and writes the debrief, and every result shows where it ran.

**Platform:** Multi-platform — iOS (Apple Foundation Models through Firebase AI Logic) and Web / Chrome (Gemini Nano through Firebase AI Logic)

**Built with:** Swift, SwiftUI, SwiftData, MapKit, App Intents (Siri), JavaScript, HTML/CSS, Firebase AI Logic (hybrid inference on iOS and Web), Apple Foundation Models, Gemini Nano (Chrome Prompt API), Gemini Developer API (`gemini-3.5-flash-lite`), Firebase App Check (App Attest & reCAPTCHA Enterprise), Firebase Hosting, Apple Speech, Core Location, PhotosUI, GitHub Actions, XcodeGen

### Inspiration

Golf apps fail exactly where they are used. Courses have dead zones, your
hands are full between shots, and a round's data is personal. Logging
"8 iron, short and right" should not need a data connection on the 14th tee.
Hybrid inference fixes that: the on-course work runs on the phone, and the
cloud does what the cloud is better at.

### What it does

- **Hands-free voice logging.** Tap the mic and say the shot. Speech
  recognition is forced on-device, and the on-device model (Apple Foundation
  Models through Firebase AI Logic) turns the words into a shot record: club,
  yards, direction, where it finished. It works in Airplane Mode.
- **An offline caddie.** The app computes your round stats in code; the
  on-device model turns them into a two-sentence read ("your irons are missing
  right; favour the left side of greens").
- **Scorecard photo → pars, tees and yardages, routed to the cloud by capability.** The same
  prefer-on-device session receives the photo. Apple's on-device model takes
  text only, so Firebase AI Logic falls back to Gemini, and the badge visibly
  flips from On-device to Cloud. Pick your tees; the course is saved on the
  phone for next time, so setup happens once.
- **"Log a shot in Rounds" with Siri.** Siri asks for the shot and it goes
  through the same parser and prefer-on-device model; Siri reads back what was
  logged and where the AI ran.
- **Ask your caddie, offline, streamed.** The answer appears as the on-device
  model writes it. "What club from 150?" is answered on-device from
  the round's computed facts and your own club distances.
- **Club for a distance.** Type the yards; the app picks the club whose median
  logged distance is closest. Plain math.
- **A "Where the AI ran" scoreboard** on the summary: shots per source, average
  latency, and how much of the round needed no signal.
- **A post-round debrief, prefer-cloud.** Gemini writes three short paragraphs
  from the whole round; with no signal, the same session falls back to the
  on-device model. Diagnostics runs all four inference modes (prefer
  on-device, prefer cloud, only on-device, only cloud) on demand.
- **GPS-measured shot distances**, offline, shown with their error margin, and a
  satellite shot map (Apple MapKit, no API key) on the summary.
- **Rounds Review (Chrome web companion).** Tap **Copy link for Chrome** (or
  **Share**) on the iPhone round summary to open the round at
  `https://statlab-rounds-companion.web.app` via the `#r=` URL fragment (no
  server upload). Review hole-by-hole shots and club yardage medians in plain
  code, then generate a debrief or ask questions powered by **Gemini Nano in
  Chrome** via Firebase AI Logic hybrid inference—with all four inference modes
  selectable and App Check (reCAPTCHA Enterprise) enforced.
- **Every AI result shows where it ran** (On-device / Cloud), the model name
  and the latency, from the SDK's own report, never guessed.

### How we built it

- **Firebase AI Logic hybrid inference.** Every call opens
  `generativeModelSession(model: HybridModel(primary: SystemLanguageModel.default, secondary: geminiModel(...)))`,
  a fresh session each time, because the SDK only falls back while the
  on-device session has no history. The badge compares
  `response.rawResponse.modelVersion` with the system model's name. The debrief
  uses a prefer-cloud hybrid session (`HybridModel(primary: gemini, secondary: system)`),
  and the caddie streams responses via `streamResponse(to:)`. App Check uses App
  Attest in TestFlight builds.
- **We read the SDK source, not just the docs.** The hybrid API was removed in
  firebase-ios-sdk 13.0.0, so the app is pinned to 12.19.3, the last release
  with it. The image fallback we rely on is in the SDK's `Part.swift` and
  `HybridModelSession.swift`.
- **Guardrails so the model never invents your round.** A deterministic
  shorthand parser reads the golfer's words. The model's rewrite must pass the
  same parser and a plausibility check, and it can only fill gaps; the
  golfer's words always win. The caddie and the debrief receive a facts sheet
  computed in code, and an answer containing any number that is not in the
  facts is discarded. The scorecard read only accepts 9 or 18 pars of 3 to 6.
  70 unit tests (60 Swift in RoundsKit, 10 JS in web/test) verify parsers,
  stats, club math, and number-guard logic.
- **Two platforms, one hybrid architecture.** On iOS (`firebase-ios-sdk` 12.19.3)
  the primary model is `SystemLanguageModel.default`; on Chrome (`firebase` 13.4.0)
  the primary model is Gemini Nano via `InferenceMode.PREFER_ON_DEVICE`, falling
  back seamlessly to `gemini-3.5-flash-lite` on both platforms.
- **Windows to iPhone, with no Mac.** The app was written on Windows. GitHub
  Actions on an Xcode 27 runner runs the tests, compiles, signs and uploads to
  TestFlight on every push, so each change reached the iPhone in about 15
  minutes.

### Challenges we ran into

- The hybrid docs described an API that the latest SDK had removed. Reading
  the changelog and source found it, and pinning 12.19.3 kept the SDK's own
  routing report.
- Making the model trustworthy for numbers: models are fluent with figures they
  invent, so every number the user sees is computed in code, and model answers
  are checked against it.
- Signing and uploading iOS builds from CI without a Mac and without an Admin
  API key: manual signing with a dedicated certificate, created through the
  App Store Connect API.

### Accomplishments that we're proud of

- On the first day, the on-device path ran on a real iPhone, in Airplane Mode,
  with the SDK reporting `apple-foundation-models-system-language-model`.
- Routing by capability that the user can see: the same session answers text
  on-device and a photo in the cloud.
- A logger that still saves your shot when the model fails, because the model
  is an assistant, not the source of truth.

### What we learned

On-device models are fast and private enough to do real work mid-round. The
design win is deciding what each layer is trusted with: code owns facts,
models own language, and the user can always see which model answered.

### What's next for Rounds

Rounds is part of the StatLab family of apps from Luh Labs LLC and will link
into StatLab Sports Network: rounds logged offline will sync via Firestore
once back online alongside multi-round club dispersion trends and tee-shot
heatmaps.

### Pre-existing work

None. Every file in the repository was written between November 23 and
November 30, 2026, for this contest; the commit history shows the order.
Third-party libraries are listed in the README.

## Testing instructions (for the Devpost form)

**Option 1 — Instant Web / Chrome test (no iPhone or login required):**

1. Open <https://statlab-rounds-companion.web.app> in desktop Chrome.
2. Click **Try a sample round** to open the 9-hole round dashboard (hole-by-hole
   shots, computed stats, and plain-math club yardage lookup).
3. Click **Write the debrief** or **Ask** (e.g., "Where did I lose the most
   strokes?").
   - With **Gemini Nano** enabled (desktop Chrome 139+ with
     `chrome://flags/#prompt-api-for-gemini-nano` turned on), the badge reads
     **On-device** (`inferenceSource: on_device`).
   - In any other browser, the same request falls back to Gemini in the cloud
     via App Check (reCAPTCHA Enterprise) and the badge reads **Cloud**
     (`inferenceSource: in_cloud`).
4. Switch the inference mode radio buttons (**Prefer on-device**, **Only
   on-device**, **Prefer cloud**, **Only cloud**) to test all four Firebase AI
   Logic modes and watch the **Where the AI ran** scoreboard update.

**Option 2 — iOS app (TestFlight or build from source):**

Requirements: an iPhone that supports Apple Intelligence (iPhone 15 Pro or
newer) with Apple Intelligence turned on and its model downloaded.

1. Install Rounds by StatLab from the TestFlight link in the form (or build
   from `ios/` using Xcode 27 and your own `GoogleService-Info.plist`).
2. **Diagnostics** → **Run hybrid call (Prefer on-device)**: the badge reads
   **On-device**.
3. **Start a round** → **Read pars and tees from a scorecard photo** and pick
   any scorecard photo: the pars and tees fill in, and the badge reads
   **Cloud** (the on-device model cannot read images). Pick your tees and tap
   **Start**.
4. On hole 1, tap the mic and say a shot, or tap an example. Each shot shows
   its badge and latency.
5. Turn on **Airplane Mode**: a live **No signal** banner appears. Log more
   shots, then tap **Get a read** on the caddie card, or ask it "what club from
   150?": both still run **On-device**.
6. Turn Airplane Mode off → **Round summary**: **Where the AI ran** shows the
   routing in numbers. Tap **Write the debrief** (Cloud), then tap **Copy link
   for Chrome** to open the exact round in **Rounds Review**.

No account or login is needed.

## Demo video script (under 3 minutes)

Record on the iPhone with screen recording plus voice-over. Before recording,
turn on Do Not Disturb, clear any Live Activities (no third-party logos may
appear in the video), and keep Location **off** if recording indoors at home so
the summary's MapKit satellite shot map does not show your street/address.

| Time | Show | Say |
|---|---|---|
| 0:00–0:15 | Home screen, then the app opening | "Golf apps fail where they're used: dead zones, full hands, personal data. Rounds runs on the phone first." |
| 0:15–0:35 | Diagnostics → Run hybrid call → On-device badge and `modelVersion` | "Every AI call goes through Firebase AI Logic hybrid inference. This one ran on Apple's on-device model: the SDK says so, not us." |
| 0:35–1:00 | Start a round → scorecard photo → Cloud badge, pars filled | "A scorecard photo goes through the same session. The on-device model can't read images, so Firebase routes it to Gemini, and the badge flips to Cloud." |
| 1:00–1:25 | Control Center: turn on **Airplane Mode** | "Now no signal, like the back nine." |
| 1:25–1:55 | Mic → speak "seven iron, pushed it right into the bunker" → shot row with On-device badge; one more shot by voice | "Hands-free. Speech and the model both run on the phone. My words always win: the model only fills gaps, and a parser checks it." |
| 1:55–2:15 | Caddie card → ask "what club from 150?" (On-device) | "Still offline, I can ask my caddie. It answers from my own club distances and the stats the app computed; if it invents a number, the answer is thrown out." |
| 2:15–2:30 | Airplane Mode off → Summary: Where the AI ran, then Write the debrief (Cloud) | "The summary shows where every call ran. Back online, Gemini writes the full debrief from the same computed facts." |
| 2:30–2:50 | Tap **Copy link for Chrome** → open link in desktop Chrome, Rounds Review: **Show shots** / club math, **Write the debrief** → **On-device** (Gemini Nano) badge, then **Only cloud** → **Cloud** | "Back home, one link opens the round in Chrome. Firebase AI Logic runs Gemini Nano right in the browser, the same hybrid call on a second platform." |
| 2:50–2:58 | Summary stats, then the GitHub README | "On-device where it matters, cloud where it helps, and always visible. Open source, built for #BuildHybridAI." |
