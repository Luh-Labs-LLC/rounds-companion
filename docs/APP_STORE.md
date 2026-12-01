# App Store and TestFlight content

Everything to type into App Store Connect for **Rounds by StatLab**, in the
order App Store Connect shows it. Things that never go in this file (the repo is public): the
feedback email, the review contact's name, phone and email, the Firebase
project name or IDs. Type those into App Store Connect directly.

Sources, read 2026-11-23: Apple's App Store Connect help pages (field
limits and screenshot sizes came partly from summaries of those pages, so
App Store Connect's own counters are the final word), Apple's App Privacy
Details page, Google's Gemini API terms
(https://aistudio.google.com/docs/terms, where ai.google.dev/gemini-api/terms
redirects), and Firebase's App Store data-collection page.

## What is built, and which text depends on it

**Every claim must be true of the build it ships with.** Status as of
build 1.0, 2026-12-01:

| Feature | Status | Text that claims it |
|---|---|---|
| Hybrid calls, On-device/Cloud badge on every AI result | Built | Description "See where the AI ran", App Review notes |
| Shot logging by text or voice, offline | Built | Subtitle, Promotional Text, Description, App Review notes, screenshot 1 |
| "Log a shot in Rounds" with Siri | Built | Description bullet, App Review notes |
| GPS-measured shot distance | Built | Promotional Text, Description bullet |
| Caddie read and "ask your caddie" | Built | Description bullet, App Review notes, screenshot 2 |
| Club suggestions (plain math) | Built | Description bullet, screenshot 3 |
| Scorecard photo to pars (cloud) | Built | Description bullet, PRIVACY.md "The cloud model" |
| Round stats | Built | Description bullet, screenshot 4 |
| Satellite shot map (MapKit) | Built | Description bullet, PRIVACY.md "Location" |
| Cloud debrief | Built | Promotional Text, Description bullet, screenshot 5 |
| Round review link (data in the URL fragment, never sent to a server) | Built | Description bullet |
| Round sync | **Not built** | Nothing claims it |

App Privacy: microphone audio, speech and location never leave the phone, so
they are not "collected" in Apple's sense. A scorecard photo is sent to
Google's Gemini when the golfer chooses one; answer the Photos row for that.

Before each submission, cut or rewrite every block whose feature did not ship.

## Decide first

### The Gemini tier: decided, Blaze (2026-12-01)

The owner chose the **Blaze plan with tight limits** until the app has users.
With billing on, cloud calls are Gemini API **Paid Services**: Google does
not use prompts or responses to improve its products, and logs them for a
limited period only to detect Prohibited Use Policy violations
(<https://aistudio.google.com/docs/terms>, read 2026-12-01). That removes the
unpaid tier's bars on under-18 users and on the EEA, UK and Switzerland.
[PRIVACY.md](PRIVACY.md) says this; App Privacy drops "Other Purposes".

Limits (Firebase docs, docs/ai-logic/quotas and
docs/projects/billing/spend-caps, read 2026-12-01):

1. **Spend cap budget** (Preview) for Firebase AI Logic: at 100% Cloud Billing
   pauses the service for the rest of the month. Enforcement lags by minutes,
   so set it below the true ceiling.
2. **Per-user rate limit:** Google Cloud console > Firebase AI Logic API
   (`firebasevertexai.googleapis.com`) > Quotas & System Limits > "Generate
   content requests" per user per minute. Default 100; a golfer needs far
   fewer.
3. **Project quota:** Generative Language API
   (`generativelanguage.googleapis.com`) > Quotas: lower requests per day.
4. An alerts-only budget does not stop spending; it only emails.

### Where the app is sold

- **China mainland:** App Compliance lists "Security Assessment" and "AI
  Generated or Synthetic Content" as missing. Google's Gemini API is not
  offered there. Remove China mainland from availability; both items then
  stop applying.
- **EU (Digital Services Act):** selling in the EU requires declaring trader
  status. As a business, Luh Labs LLC is a trader, and its address, phone and
  email are then shown on EU storefronts. Declare trader status before
  release, or leave the EU out until then.

## App Information

**Name:** `Rounds by StatLab` (17 of 30). The home-screen label stays
"Rounds" (`CFBundleDisplayName` in `ios/project.yml`).

**Subtitle** (max 30):

```text
Golf shot log & round debrief
```

**Primary category:** Sports. **Secondary:** leave empty (or Utilities).

**Content Rights:** "Yes, it contains, shows, or accesses third-party
content, and I have the necessary rights." The satellite shot map shows
Apple MapKit imagery, which apps may display under Apple's developer
agreement. Everything else is text the user typed or text generated for them.

**Age Ratings:** answer None / No to everything:

- In-App Controls: Parental Controls No; Age Assurance No.
- Capabilities: Unrestricted Web Access No; User-Generated Content No (shot
  notes are private; a synced round is opened only by someone given its code);
  Social Media No; Messaging and Chat No; Shared Location No; Advertising No.
- Mature Themes, Medical or Wellness, Sexuality or Nudity, Violence,
  Chance-Based Activities (Gambling, Contests, Loot Boxes): None.

That yields the lowest rating, which Blaze (paid Gemini) allows.

**App Encryption Documentation:** not needed. `ios/project.yml` sets
`ITSAppUsesNonExemptEncryption: false`; the app uses only HTTPS from Apple's
system frameworks.

**App Store Server Notifications, In-App Purchases, Subscriptions, Game
Center, Custom Product Pages:** none. Leave unset.

**Regulated Medical Devices:** not applicable (Sports category, no medical
content).

## Pricing and Availability

- **Price:** Free (no Paid Applications agreement needed).
- **Availability:** all countries and regions except China mainland (and
  the EU until trader status is declared).
- **Apple silicon Macs:** uncheck "Make this app available". It is untested
  on Mac.
- **Apple Vision Pro:** leave off (already shown as not compatible).
- **Distribution:** Public.

## App Privacy

Apple counts data as "collected" when it leaves the device and you or a
partner can access it "for a period longer than what is necessary to service
the transmitted request in real time." On-device processing is not collected.

| Data type | Linked to user | Purposes | Why |
|---|---|---|---|
| User Content > Other User Content (debrief stats and shot summaries, fallback requests) | No | App Functionality | Sent to Gemini through Firebase AI Logic |
| User Content > Photos or Videos (scorecard photo, only when the golfer picks one) | No | App Functionality | Sent to Gemini to read the pars; the app does not keep it |

Not collected: audio and speech (recognized on device), precise location
(stays on the phone; MapKit only fetches map tiles for the region), the round
review link (its data is in the URL fragment, which browsers do not send).

- **Tracking:** No.
- **Firebase SDKs:** per Firebase's data-collection page, FirebaseCore
  collects nothing; FirebaseAILogic sends the SDK and Swift versions, the
  model name, the Firebase app ID and the app version; App Check sends App
  Attest attestation and assertion objects; a Firebase user agent "never
  linked to a user or device identifier" is sent. None of that is user data
  in Apple's categories, and AI monitoring (which would sample prompts) is
  not enabled. Re-check if AI monitoring is turned on.

**Privacy Policy URL:**
`https://github.com/Luh-Labs-LLC/rounds-companion/blob/post-contest/docs/PRIVACY.md`
while `main` stays frozen for judging (through 2026-12-16). Switch it to the
`main` URL once `post-contest` is merged.

## Version 1.0 page

**Header asset** (new; 5244 × 2950 or 3840 × 1646): optional. If used, the
icon's motif on true black, no screenshots inside it.

**Screenshots:** taken on the iPhone; Windows cannot make them.

- Portrait PNG or JPEG, no transparency, 1 to 10. As of 2026-12-01 App Store
  Connect asks for "iPhone with Dynamic Island (medium display)", 6.1" or
  6.3": 1179 × 2556 or 1206 × 2622. A standard (non-Plus, non-Pro Max)
  iPhone 15, 16 or 17 screenshot is already that size. The app is
  iPhone-only (`TARGETED_DEVICE_FAMILY: "1"`), so no iPad set.
- Real app screens only, sample data with no personal data and no real
  course data, the AI badge visible on every AI result.

Shot list, in store order:

1. A shorthand shot, its structured record, the **On-device** badge, Airplane
   Mode visible in the status bar. Caption: "Log shots with no signal".
2. Today's miss pattern with its badge. Caption: "Your miss pattern,
   mid-round".
3. A club suggestion for a distance. Caption: "Clubs from your own yardages".
4. Round stats. Caption: "Stats counted, not guessed".
5. The debrief with the **Cloud** badge. Caption: "A debrief when you're back
   online".

**Promotional Text** (max 170, editable without a new build):

```text
Say or type each shot, even with no signal. Rounds turns it into a shot record on your iPhone, measures distance by GPS, and writes your debrief once you're back online.
```

**Description** (max 4000, plain text):

```text
Rounds is a golf companion that keeps working where the course loses signal.

Say or type a shot the way you'd describe it, like "7i 162 pushed right, greenside bunker", and Rounds turns it into a shot record: club, distance, result, miss direction and lie. On an iPhone with Apple Intelligence, that happens on the phone itself, so it works in Airplane Mode and your notes stay on your device. Common shorthand such as "PW 95" or "driver 240 left" is read by the app's own parser on any iPhone, with or without signal.

WHAT YOU GET
• Shot logging by voice or text, mid-round, with no signal
• Hands-free logging with Siri: "Log a shot in Rounds"
• Shot distances measured by GPS from where you hit
• A caddie read on where this round's shots are going, and answers when you ask your caddie a question
• Club suggestions from your own yardages, by plain math
• Pars read from a photo of the scorecard
• Round stats counted by the app: score to par, fairways, greens in regulation, putts, misses by direction
• A satellite shot map of your round
• A post-round debrief, written from the stats the app counted
• A round review link you can share

SEE WHERE THE AI RAN
Every AI result carries a badge, On-device or Cloud, taken from the AI system's own report of which model answered. If Apple Intelligence is off or not ready, Rounds tells you and uses the cloud model instead.

YOUR ROUNDS STAY YOURS
Rounds are saved on your iPhone. No account, no ads, no tracking. Voice is recognized on the phone and never sent anywhere. The debrief, scorecard photos and any request the phone can't answer go to a cloud model; the privacy policy explains what is sent.

REQUIREMENTS
On-device AI needs an iPhone that supports Apple Intelligence, with Apple Intelligence turned on. Without it, AI features use the cloud model and need a connection. The debrief, scorecard reading and satellite map always need a connection.

Rounds is part of the StatLab family of apps from Luh Labs LLC.
```

**Keywords** (max 100 bytes; commas, no spaces after them; words in the name
are already indexed):

```text
golf,shot tracker,golf stats,offline,voice,caddie,club distances,yardage,GPS,fairways,greens,putts
```

**Support URL:** `https://github.com/Luh-Labs-LLC/rounds-companion/issues`
(must lead to a way to contact you; swap in a StatLab support page if one
exists).

**Marketing URL** (optional): `https://github.com/Luh-Labs-LLC/rounds-companion`

**Version:** 1.0, matching `MARKETING_VERSION` in `ios/project.yml` (bumped
from 0.1.0 on 2026-12-01 on the `post-contest` branch, whose pushes CI
also uploads to TestFlight).

**Copyright:** `2026 Luh Labs LLC`

**Routing App Coverage File, App Clip, iMessage App, Game Center:** none.

**Build:** pick the TestFlight build. No export documentation (see App
Encryption above).

**Sign-in required:** unchecked. No account exists.

**Contact Information:** fill in App Store Connect.

**Notes** (max 4000):

```text
No sign-in is required. Rounds uses Firebase AI Logic hybrid inference: it prefers Apple's on-device Foundation Models and falls back to Google Gemini in the cloud. Every AI result shows a badge, On-device or Cloud, read from the SDK's report of which model answered.

To test on-device: use an iPhone with Apple Intelligence on, start a round, turn on Airplane Mode, and log a shot such as "7i 162 pushed right" by typing or with the mic. The caddie card answers On-device. To test the cloud path: finish the round with a connection and open the debrief, or turn Apple Intelligence off and ask your caddie a question.

Siri: say "Log a shot in Rounds" while a round is open.

Location is used only while a round is open, to measure shot distance. Statistics are counted by the app's own code; the AI model only writes text about them.
```

**Version release:** "Manually release this version", so approval cannot
make it live before the Blaze limits are set and judging ends (2026-12-16).

## TestFlight: Test Information

**Privacy Policy URL and Marketing URL:** as above. **Feedback Email and
Beta App Review contact:** fill in App Store Connect. **Sign-in required:** No.

### For the current probe build

**Beta App Description:**

```text
Rounds by StatLab is an offline-first golf companion in early testing. This build checks one thing: an AI request that prefers the on-device model through Apple Intelligence and falls back to the cloud. Each answer shows whether it ran on your iPhone or in the cloud, and how long it took.
```

**What to Test:**

```text
1. Open the app. The "On-device model" row should say Available (Settings > Apple Intelligence & Siri must be on).
2. Tap "Run hybrid call". Check the answer appears with an "On-device" badge and a latency.
3. Turn on Airplane Mode and tap it again. It should still answer On-device.
4. Turn Apple Intelligence off and tap it with signal. It should answer with a "Cloud" badge.
Report the modelVersion text and the badge for each run.
```

**Review notes:**

```text
No sign-in. The app sends one fixed prompt through Firebase AI Logic, which prefers Apple's on-device Foundation Models and falls back to Google Gemini in the cloud. The screen shows which model answered, as reported by the SDK. On a device without Apple Intelligence the request goes to the cloud model and needs a connection.
```

### Once shot logging ships

**Beta App Description:**

```text
Rounds by StatLab is an offline-first golf companion. You log shots in plain shorthand and an on-device model turns them into structured records, even with no signal. Each AI result shows whether it ran on your iPhone or in the cloud. On-device AI needs an iPhone with Apple Intelligence turned on; otherwise requests go to the cloud model.
```

Rewrite What to Test for each build as features land.

## App icon

Drawn by [tools/make_icon.py](../tools/make_icon.py) in the style of the
StatLab Sports Network dark-mode icon: a faceted neon putting green with a
cup, a purple leaning pin whose pennant is the StatLab red, amber and green
bars, and a golf ball with the mint trend arrow rising from it, on true black. 1024 × 1024, RGB, no alpha, square corners
(iOS applies the mask).

## Character counts

Measured 2026-12-01 with Python (`len()` for characters, UTF-8 for bytes).
Promotional Text and Keywords are close to their limits: re-count after any
edit.

| Field | Limit | Count |
|---|---|---|
| Name | 30 | 17 |
| Subtitle | 30 | 29 |
| Promotional Text | 170 | 169 |
| Description | 4000 | 1975 |
| Keywords | 100 bytes | 98 bytes |
| App Review Notes | 4000 | 835 |
| Beta App Description (probe) | none stated | 289 |
| Beta App Description (shot logging) | none stated | 340 |
| What to Test (probe) | none confirmed | 434 |
