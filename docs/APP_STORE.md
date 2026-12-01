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
build 0.1.0 (11), 2026-11-30:

| Feature | Status | Text that claims it |
|---|---|---|
| Hybrid call, On-device/Cloud badge, latency, model status | Built (Diagnostics screen, and a badge on every AI result) | Description "See where the AI ran" |
| Shot logging from shorthand or plain words, offline; voice logging | Built | Subtitle, Promotional Text, Description paras 1–2 and first bullet, App Review notes, screenshot 1 |
| Rounds saved on the phone | Built | Description "Your rounds stay yours", PRIVACY.md "What stays on your iPhone" |
| Miss pattern (caddie card) | Built | Description bullet, screenshot 2 |
| GPS-measured shot distance | Built | Not yet in the Description; add a bullet if wanted |
| Scorecard photo to pars (cloud) | Built | Not yet in the Description; PRIVACY.md "The cloud model" covers it |
| Club suggestions | **Not built** | Remove the Description bullet and screenshot 3 |
| Round stats | Built | Description bullet, App Review notes, screenshot 4 |
| Cloud debrief | Built | Promotional Text, Description bullet, screenshot 5, PRIVACY.md "The cloud model" |
| Round sync | **Not built** | PRIVACY.md no longer mentions it; drop the App Privacy sync rows |

App Privacy: microphone audio, speech and location never leave the phone, so
they are not "collected" in Apple's sense. A scorecard photo is sent to
Google's Gemini when the golfer chooses one; answer the Photos row for that.

Before each submission, cut or rewrite every block whose feature did not ship.

## Decide first

### The Gemini no-cost tier

The Firebase project is on the Spark plan, so cloud calls use the Gemini
API's **Unpaid Services**. Google's terms for that tier say:

- Google uses submitted content and responses "to provide, improve, and
  develop" its products, and "human reviewers may read, annotate, and
  process" them.
- "Do not submit sensitive, confidential, or personal information to the
  Unpaid Services."
- The APIs are for people 18 or older, and the unpaid tier must not be used
  in an app "directed towards or is likely to be accessed by individuals
  under the age of 18."
- "You may use only Paid Services when making API Clients available to users
  in the European Economic Area", Switzerland and the UK.

An internal TestFlight build on the owner's phone is unaffected. A public
TestFlight link or an App Store release needs one of:

1. **Blaze plan.** Linking the Firebase project to Cloud Billing makes the
   calls Paid Services, which Google does not use to improve its products.
   Flash-Lite costs little at this volume; a budget alert caps surprises.
   Then simplify the "cloud model" paragraph in [PRIVACY.md](PRIVACY.md) and
   drop "Other Purposes" from the App Privacy answers.
2. **Stay on Spark.** Remove the EEA, the UK and Switzerland in Pricing and
   Availability, keep PRIVACY.md as written, and accept that the under-18
   restriction sits awkwardly with a golf app.

### Where the app is sold

- **China mainland:** App Compliance lists "Security Assessment" and "AI
  Generated or Synthetic Content" as missing. Google's Gemini API is not
  offered there. Remove China mainland from availability; both items then
  stop applying.
- **EU (Digital Services Act):** selling in the EU requires declaring trader
  status. As a business, Luh Labs LLC is a trader, and its address, phone and
  email are then shown on EU storefronts. On Spark the EU is excluded anyway
  (above).

## App Information

**Name:** `Rounds by StatLab` (17 of 30). The home-screen label stays
"Rounds" (`CFBundleDisplayName` in `ios/project.yml`).

**Subtitle** (max 30):

```text
Golf shot log & round debrief
```

**Primary category:** Sports. **Secondary:** leave empty (or Utilities).

**Content Rights:** "No, it does not contain, show, or access third-party
content." The app shows text the user typed and text generated for them;
it shows no licensed media.

**Age Ratings:** answer None / No to everything:

- In-App Controls: Parental Controls No; Age Assurance No.
- Capabilities: Unrestricted Web Access No; User-Generated Content No (shot
  notes are private; a synced round is opened only by someone given its code);
  Social Media No; Messaging and Chat No; Shared Location No; Advertising No.
- Mature Themes, Medical or Wellness, Sexuality or Nudity, Violence,
  Chance-Based Activities (Gambling, Contests, Loot Boxes): None.

That yields the lowest rating. It does not satisfy Google's under-18 rule on
Spark (see above).

**App Encryption Documentation:** not needed. `ios/project.yml` sets
`ITSAppUsesNonExemptEncryption: false`; the app uses only HTTPS from Apple's
system frameworks.

**App Store Server Notifications, In-App Purchases, Subscriptions, Game
Center, Custom Product Pages:** none. Leave unset.

**Regulated Medical Devices:** not applicable (Sports category, no medical
content).

## Pricing and Availability

- **Price:** Free (no Paid Applications agreement needed).
- **Availability:** all countries and regions except China mainland, and
  except the EEA, UK and Switzerland if staying on Spark.
- **Apple silicon Macs:** uncheck "Make this app available". It is untested
  on Mac.
- **Apple Vision Pro:** leave off (already shown as not compatible).
- **Distribution:** Public.

## App Privacy

Apple counts data as "collected" when it leaves the device and you or a
partner can access it "for a period longer than what is necessary to service
the transmitted request in real time." On-device processing is not collected.

| Data type | Linked to user | Purposes | When it applies |
|---|---|---|---|
| User Content > Other User Content (text sent to Gemini) | No | App Functionality; also Other Purposes while on Spark | Every build that can fall back to the cloud. The probe sends only a fixed prompt, so it collects none |
| User Content > Other User Content (synced rounds) | Yes | App Functionality | Only if round sync ships |
| Identifiers > User ID (anonymous Firebase UID) | Yes | App Functionality | Only if round sync ships |

- **Tracking:** No.
- **Firebase SDKs:** per Firebase's data-collection page, FirebaseCore
  collects nothing; FirebaseAILogic sends the SDK and Swift versions, the
  model name, the Firebase app ID and the app version; App Check sends App
  Attest attestation and assertion objects; a Firebase user agent "never
  linked to a user or device identifier" is sent. None of that is user data
  in Apple's categories, and AI monitoring (which would sample prompts) is
  not enabled. Re-check if AI monitoring is turned on.
- If sync does not ship, drop its two rows here and its section in
  [PRIVACY.md](PRIVACY.md).

**Privacy Policy URL:**
`https://github.com/Luh-Labs-LLC/rounds-companion/blob/main/docs/PRIVACY.md`
(live only once PRIVACY.md is on `main`).

## Version 1.0 page

**Header asset** (new; 5244 × 2950 or 3840 × 1646): optional. If used, the
icon's motif on true black, no screenshots inside it.

**Screenshots:** taken on the iPhone; Windows cannot make them.

- Portrait PNG or JPEG, no transparency, 1 to 10 per size. Upload the set the
  media manager asks for first; for a 6.9-inch display that is 1320 × 2868
  (1290 × 2796 also accepted), and smaller sizes are scaled from it.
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
Log every shot in plain shorthand, even with no signal. Rounds turns it into a clean shot record on your iPhone, then writes your round debrief once you're back online.
```

**Description** (max 4000, plain text):

```text
Rounds is a golf companion that keeps working where the course loses signal.

Type a shot the way you'd say it, like "7i 162 pushed right, greenside bunker", and Rounds turns it into a shot record: club, distance, result, miss direction and lie. On an iPhone with Apple Intelligence, that happens on the phone itself, so it works in Airplane Mode and your notes stay on your device. Common shorthand such as "PW 95" or "driver 240 left" is read by the app's own parser on any iPhone, with or without signal.

WHAT YOU GET
• Shot logging in plain shorthand, mid-round, with no signal
• Today's miss pattern: a two-sentence read on where this round's shots are going
• Club suggestions from your own carry yardages, by plain math
• Round stats counted by the app: fairways, greens, putts, misses by direction
• A post-round debrief, written once you're back online from the stats the app counted

SEE WHERE THE AI RAN
Every AI result carries a badge, On-device or Cloud, taken from the AI system's own report of which model answered, with how long it took. If Apple Intelligence is off or not ready, Rounds tells you and uses the cloud model instead.

YOUR ROUNDS STAY YOURS
Rounds are saved on your iPhone. No account, no ads, no tracking. On-device results never leave the phone. What goes to the cloud model is explained in the privacy policy.

REQUIREMENTS
On-device AI needs an iPhone that supports Apple Intelligence, with Apple Intelligence turned on. Without it, AI features use the cloud model and need a connection.

Rounds is part of the StatLab family of apps from Luh Labs LLC.
```

**Keywords** (max 100 bytes; commas, no spaces after them; words in the name
are already indexed):

```text
golf,shot tracker,shot log,golf stats,offline,club distances,yardage,fairways,greens,putts,debrief
```

**Support URL:** `https://github.com/Luh-Labs-LLC/rounds-companion/issues`
(must lead to a way to contact you; swap in a StatLab support page if one
exists).

**Marketing URL** (optional): `https://github.com/Luh-Labs-LLC/rounds-companion`

**Version:** 1.0. The build's version must match: `MARKETING_VERSION` in
`ios/project.yml` is 0.1.0 and has to become 1.0 before the build you submit.

**Copyright:** `2026 Luh Labs LLC`

**Routing App Coverage File, App Clip, iMessage App, Game Center:** none.

**Build:** pick the TestFlight build. No export documentation (see App
Encryption above).

**Sign-in required:** unchecked. No account exists.

**Contact Information:** fill in App Store Connect.

**Notes** (max 4000):

```text
No sign-in is required. Rounds uses Firebase AI Logic hybrid inference: it prefers Apple's on-device Foundation Models and falls back to Google Gemini in the cloud. Every AI result shows a badge, On-device or Cloud, read from the SDK's report of which model answered.

To test on-device: use an iPhone with Apple Intelligence on, turn on Airplane Mode, and log a shot such as "7i 162 pushed right". To test the cloud path: turn Apple Intelligence off, or use a device without it, with a connection.

Statistics are counted by the app's own code; the AI model only writes text about them.
```

**Version release:** "Manually release this version", so approval cannot
make it live before the Spark decision and the contest deadline are settled.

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

Measured 2026-11-23 with Python (`len()` for characters, UTF-8 for bytes).
Promotional Text and Keywords are close to their limits: re-count after any
edit.

| Field | Limit | Count |
|---|---|---|
| Name | 30 | 17 |
| Subtitle | 30 | 29 |
| Promotional Text | 170 | 168 |
| Description | 4000 | 1588 |
| Keywords | 100 bytes | 98 bytes |
| App Review Notes | 4000 | 587 |
| Beta App Description (probe) | none stated | 289 |
| Beta App Description (shot logging) | none stated | 340 |
| What to Test (probe) | none confirmed | 434 |
