# Privacy Policy: Rounds by StatLab

Effective December 1, 2026. Rounds by StatLab ("Rounds") is an iPhone app
made by Luh Labs LLC, part of the StatLab family of apps.

## The short version

- Your rounds and shots are stored on your iPhone.
- Voice logging and the on-device model run on the phone; that audio and text
  never leave it.
- Some requests go to a cloud model (Google Gemini through Firebase): the
  post-round debrief, a scorecard photo you choose to read, and any request
  the on-device model cannot answer. Every AI result shows which one answered.
- No account, no ads, no tracking, no analytics, no selling of data.

## What stays on your iPhone

Rounds, pars, shots, the words you typed or said for each shot, where each
shot was hit from (if you allow location), round statistics and AI results
are saved in the app's storage on your device. Deleting a round deletes it;
deleting the app deletes everything.

- **Shot notes** (for example "7i 162 pushed right") are read by the app's own
  parser and by Apple's on-device model through Apple Intelligence, when your
  iPhone supports it and Apple Intelligence is on. That processing happens on
  the phone.
- **Microphone and speech recognition** are used only while you hold a shot
  open with the mic button. Recognition is set to run on the device only, so
  audio is not sent anywhere and is not stored; only the resulting text is
  saved with the shot.
- **Location** is used while a round is open, to measure how far each shot
  went and place pins on the round summary's shot map. Positions are saved with
  your shots on the phone and are never sent to our servers; when you view the
  summary map online, Apple MapKit fetches satellite imagery tiles for that
  map region.
- **The caddie card** sends statistics the app computed to the on-device model.

## The cloud model

Some requests go to a cloud model (Google Gemini, reached through Google's
Firebase AI Logic service):

- the post-round debrief, which sends the statistics the app computed for
  that round and a short summary of each shot (club, distance, direction,
  where it finished);
- a scorecard photo, when you choose one to read the pars: the on-device
  model cannot read images, so the photo is sent to the cloud model. The app
  does not keep the photo;
- any on-device request that falls back to the cloud, for example when Apple
  Intelligence is off, not supported on your iPhone, or not ready.

Every AI result in the app shows whether it ran on-device or in the cloud.

The app uses Google's paid Gemini API service. Under Google's terms for
paid use, Google does not use what is sent or the responses to improve its
products. Google keeps them for a limited period only to detect misuse of its
service and for legal requirements, and authorized Google staff may review
content its safety systems flag. Google's terms:
<https://aistudio.google.com/docs/terms>. Shot notes do not need names or
contact details, and a scorecard photo needs only the scorecard.

## Keeping the service from being abused

The app uses Firebase App Check with Apple's App Attest, which lets Firebase
confirm that requests come from a genuine copy of the app on a real Apple
device. Firebase's SDKs also send technical details with each request: the
SDK version, the app version and the AI model's name. None of this includes
your name, contact details or what you typed.

## What we do not do

We do not sell data, show ads, track you across apps or websites, or use
analytics SDKs. There is no account and no server of our own. We do not
knowingly collect information from children.

## Changes

If this policy changes, the new version is published at this address with a
new effective date. The full history is in this repository's commit log.

## Contact

Luh Labs LLC. Open an issue at
https://github.com/Luh-Labs-LLC/rounds-companion/issues, or use the support
contact on the app's App Store page.
