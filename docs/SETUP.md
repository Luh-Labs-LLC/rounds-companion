# Setup: accounts, secrets and the build path

## Owner setup (the owner does these; an agent cannot)

All rows were done by 2026-11-24; the kill check passed on the owner's iPhone.

| Item | Status | Notes |
|---|---|---|
| Devpost registration for #BuildHybridAI, as an organization (Luh Labs LLC) | Done | Submitter type "Organization" |
| iPhone on **iOS 27** with Apple Intelligence on and its model downloaded | Done | Settings → Apple Intelligence & Siri |
| Firebase project for this app, Spark plan | Done | AI Logic on the **Gemini Developer API**; App Check enabled |
| Apple App ID with the **App Attest** capability | Done | `com.getstatlab.roundscompanion`; it lives only in `PRODUCT_BUNDLE_IDENTIFIER` in `ios/project.yml` |
| iOS app registered in Firebase, `GoogleService-Info.plist` downloaded | Done | Its `BUNDLE_ID` matches the App ID. It is a secret, never in the repo |
| App Check: the iOS app registered with **App Attest** | Done | TestFlight builds are Release builds and use App Attest; Debug builds use the debug provider |
| App Store Connect record ("Rounds by StatLab") + TestFlight internal group | Done | Internal builds need no App Review |
| App Store Connect API key for CI | Done | Role **App Manager**. It only uploads; it cannot use cloud-managed signing, so CI signs manually (below) |
| Apple Distribution certificate + App Store profile for this app | Done | Created through the App Store Connect API with the App Manager key: certificate for this app only, profile "Rounds Companion App Store". Both expire 2027-11-24 |
| GitHub Actions secrets (below) | Done | Set with `gh secret set` |

## The build path

Agents work on Windows and cannot compile Swift. Builds run on GitHub
Actions macOS runners (free for public repos), then go to TestFlight:

1. Push to `main` (or run the workflow by hand).
2. `.github/workflows/ios.yml`, job **compile** on the `xcode-27` runner
   (ships Xcode 27.0, 27.1 and 27.2; the workflow selects 27.1):
   `swift test` for `ios/RoundsKit`, then XcodeGen generates the project from
   `ios/project.yml` with the placeholder Firebase config and the app is built
   for device without signing. Needs no secrets.
3. Job **testflight** (main only; skips with a notice if a secret is missing):
   installs the distribution certificate into a throwaway keychain and the
   profile into Xcode's profile folders, writes the Firebase config, archives
   with **manual** signing (Release config in `ios/project.yml`; build number
   = workflow run number), and exports with `destination=upload` using the API
   key. Never switch to cloud signing: it needs an Admin key.
4. The owner installs from TestFlight on the iPhone.

## The app on disk

- `ios/project.yml`: XcodeGen spec. The `.xcodeproj` is generated and gitignored.
- `ios/RoundsCompanion/`: SwiftUI sources, asset catalog, and
  `GoogleService-Info.plist.example`. For a local Mac build, put the real
  plist next to the example, then `cd ios && xcodegen generate`.
- `tools/make_icon.py`: draws the app icon (Pillow), in the style of the
  StatLab Sports Network dark-mode icon.
- `docs/APP_STORE.md`: paste-ready App Store and TestFlight text, privacy
  answers and screenshot list. Read its "Decide first" section before any
  public build.
- `docs/PRIVACY.md`: the privacy policy. Its GitHub URL on `main` is the
  privacy policy URL in App Store Connect, so it must be pushed first.

## Secrets contract

Names the workflow expects. Values never appear in the repo, logs or docs.

| Secret | Contents |
|---|---|
| `APPLE_TEAM_ID` | Apple developer team ID |
| `ASC_KEY_ID` | App Store Connect API key ID (App Manager) |
| `ASC_ISSUER_ID` | App Store Connect API issuer ID |
| `ASC_KEY_P8_BASE64` | The `.p8` API key, base64-encoded |
| `IOS_DIST_P12_BASE64` | Apple Distribution certificate and private key (`.p12`), base64-encoded; the key exists nowhere else |
| `IOS_DIST_P12_PASSWORD` | Password of that `.p12` |
| `IOS_PROFILE_BASE64` | The "Rounds Companion App Store" provisioning profile, base64-encoded |
| `GOOGLE_SERVICE_INFO_PLIST_BASE64` | `GoogleService-Info.plist`, base64-encoded |

The App Check **debug token** is not a CI secret: the debug provider prints
it on the device, and the owner registers it in the Firebase console.
Release/TestFlight builds use App Attest.

## Reference docs (checked 2026-11-23)

- Hybrid inference overview: https://firebase.google.com/docs/ai-logic/hybrid
- iOS get started: https://firebase.google.com/docs/ai-logic/hybrid/ios/get-started
- iOS configuration options (inference modes): https://firebase.google.com/docs/ai-logic/hybrid/ios/configuration-options
- Apple Foundation Models framework via AI Logic: https://firebase.google.com/docs/ai-logic/apple-foundation-models-framework/get-started
- Web get started (stretch goal): https://firebase.google.com/docs/ai-logic/hybrid/web/get-started

Facts from those pages: product `FirebaseAILogic`, Swift Package Manager
only; on-device supports text generation and streaming from text input;
structured output on-device is supported but its detailed docs were marked
"coming soon". The pages are marked Experimental.

### SDK version: why 12.19.3 (verified in source, 2026-11-23)

- The hybrid docs describe an API that **13.0.0 removed**. The SDK's
  `FirebaseAI/CHANGELOG.md` for 13.0.0 says: "Removed
  `GenerativeModelSession`, `SystemLanguageModel`, `HybridModel` ... use
  `GeminiLanguageModel` via `ai.geminiLanguageModel(name:)` directly with
  Apple's native Foundation Models framework." The latest release is 13.2.0.
- In 13.x the on-device path is Apple's own `LanguageModelSession`, with no
  Firebase involvement and no SDK report of which model answered, so the
  app would have to do its own routing. That breaks the rule that the badge
  comes from the SDK's report.
- So `ios/project.yml` pins **12.19.3**, the last 12.x release. Do not bump it
  to 13.x without rewriting the routing and revisiting that rule.

API in 12.19.3 (read from `FirebaseAI/Sources`):

- `FirebaseAI.firebaseAI(backend: .googleAI())`
- `ai.geminiModel(name:)` → `GeminiModel`; `FirebaseAI.SystemLanguageModel.default`
- `HybridModel(primary:secondary:)`; prefer on-device = system model primary.
  This is the form the SDK's integration test uses.
  (`.hybridModel(primary:secondary:)` provider form also exists.)
- `ai.generativeModelSession(model:)` → `session.respond(to:)` →
  `Response<String>` with `.content` and `.rawResponse.modelVersion`.
- `modelVersion` is `"apple-foundation-models-system-language-model"` when on-device
  answered (that is the system model's `_modelName`), the Gemini version
  string when the cloud answered, `"unknown-model-version"` if absent.
- `SystemLanguageModel.default.availability`: `.available` or
  `.unavailable(.deviceNotEligible | .appleIntelligenceNotEnabled | .modelNotReady | .unknown)`.
- Availability annotations are iOS 26+, so the deployment target is iOS 26.0;
  hybrid code compiles only with Swift ≥ 6.2.3 (any Xcode 27).
- App Check: `AppCheckDebugProviderFactory()` in Debug,
  `AppAttestProviderFactory()` in Release; entitlement
  `com.apple.developer.devicecheck.appattest-environment` = `production`
  (App Check rejects sandbox tokens).
- Cloud model: `gemini-3.5-flash-lite` (models page: stable, billing not required).
