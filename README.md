# NOVA Relax Studio

**Twelve mindful, tactile mini-experiences in one calm, premium app.**
No scores to beat, no timers pressuring you, no failure states — just touch,
breathe, create and unwind. Free with respectful ads, or **NOVA Premium**
(subscription or lifetime) for the full, ad-free studio.

- **Version:** 4.1.0+7 (15 December 2026) — Phase 0 blocs 1-3: daily pause ritual, gentle streak, 90 s onboarding (all local/offline); awaiting owner review + Redmi test, not published
- **Android applicationId:** `com.elaprint.novarelax` (unchanged since V3)
- **Built with:** Flutter (stable in CI) / Dart — Material 3, deep-navy /
  cyan / gold identity, dark & light themes
- **Languages:** English, French, Arabic (full RTL support)
- **Offline-first core:** the 12 experiences, preferences and progress work
  fully offline and live only on the device (`shared_preferences`). Network
  is used only by AdMob (ads) and Google Play Billing (purchases) — see
  *Permissions & privacy* below.
- **Specification (official reference):** [`docs/CAHIER_DES_CHARGES.md`](docs/CAHIER_DES_CHARGES.md)
  (FR) — vision, the 12 experiences, Free/Premium model, Billing/ads rules,
  quality requirements, crash lessons, honest status and roadmap.
- **Migration notes:** [`docs/MIGRATION_V4.md`](docs/MIGRATION_V4.md) (FR) —
  decision record, product IDs, indicative prices, honest status and the
  store/AdMob checklist that remains outside this repo.

## Screenshots

Home and the 12 experiences (French, dark theme), plus the real 4.0.2
emulator launch capture: [`docs/screenshots/`](docs/screenshots/).

![Contact sheet — home + 12 experiences](docs/screenshots/planche-contact.png)

## The 12 experiences

Each experience has its own real touch mechanic — none is a recolor of another.

| Experience | Category | What you do |
|---|---|---|
| **Liquid Flow** | Flow | Guide flowing liquid ribbons with your finger |
| **Zen Garden** | Create | Rake soft sand and place stones in a quiet garden |
| **Soft Bubbles** | Play | Tap gentle bubbles as they drift upward |
| **Light Canvas** | Create | Paint glowing strokes with palette, brush size and undo |
| **Orbit** | Flow | Set small worlds orbiting with gravity and trails |
| **Pebble Stack** | Play | Balance smooth stones into a calm tower |
| **Breathing Glow** | Breathe | Follow a guided inhale / hold / exhale glow |
| **Star Drift** | Flow | Release stars into a slow, drifting night sky |
| **Ripple Touch** | Flow | Touch still water and watch ripples spread |
| **Color Match** | Play | Find matching colour pairs at your own pace |
| **Slow Spin** | Flow | Spin a soothing wheel and let it settle slowly |
| **Quiet Patterns** | Play | Complete gentle patterns, then shuffle a new one |

Categories: **Flow · Create · Play · Breathe**.

## Features

- Premium home: hero, deterministic "suggestion of the day", short sessions
  (1 / 3 / 5 minutes), search, category filters, favorites, and a grid of the
  12 experience cards.
- Per-experience shell: description, favorite toggle, reset, pause/resume for
  continuous animations, and a gentle "moments" counter (never a punishing
  score or countdown).
- Settings: dark/light theme, language (EN/FR/AR with RTL), sound on/off,
  haptics on/off, reduced-motion mode, optional gentle-reminder preference
  (local preference only — no system notifications are wired up), offline
  status, and "clear my data" with confirmation.
- Session memory: session count, total calm minutes, last experience, and a
  "continue" shortcut — all stored locally.
- Original synthesized sound effects and ambiences (`assets/sounds/*.wav` —
  no external audio assets) plus soft haptics.
- Accessibility-minded: reduced motion slows/freezes decorative animation,
  semantic labels on key controls, no text baked into images.
- **V4 business layer** (`lib/business/`): NOVA Premium paywall, entitlement
  handling and ads policy (banner / rewarded, never during an experience).

## NOVA Premium & ads — business model

| Plan | Product ID (Play Console) | Indicative price* |
|---|---|---|
| Monthly subscription | `nova_premium (base plan monthly)` | 4,99 € / month |
| Annual subscription | `nova_premium (base plan annual)` | 29,99 € / year |
| Lifetime (one-time, non-consumable) | `nova_premium_lifetime` | 49,99 € once |

\* Indicative starting prices from the V4 specification. The price actually
shown to users must always come from the store (`ProductDetails.price`),
never from a hardcoded string. Product IDs are immutable once created in
Play Console — create them exactly as above (see `docs/MIGRATION_V4.md` for
the `yearly` vs `annual` naming note).

Premium positioning: no ads, 4 premium themes (Forest, Dusk, Deep Ocean,
Powder Rose — light & dark palettes), 4 original sound ambiences (rain,
forest, waves, night), 3 guided programs (Sleep, Breathing, Focus),
advanced customization. A rewarded ad can also unlock Premium temporarily
for 24 hours, only on explicit user action. The free tier keeps the full
12-experience core; ads stay respectful (no interstitial during an
experience, rewarded only on explicit user action).

### Monetization status — honest note

**The SDKs are integrated, the money is not switched on yet.**

- `in_app_purchase` (Google Play Billing) and `google_mobile_ads` (AdMob)
  are declared in `pubspec.yaml` and configured on Android.
- `AndroidManifest.xml` currently carries **Google's public TEST AdMob
  App ID** (`ca-app-pub-3940256099942544~3347511713`): test ads only, zero
  revenue, and it must be replaced with the real App ID before release.
- The three products above **do not exist in Play Console yet**, so no real
  purchase can complete until Mustapha creates them (plus base plans /
  offers, prices per country, and a test track) — see the checklist in
  `docs/MIGRATION_V4.md`.
- No secret, keystore or production identifier is stored in this repo.

## Permissions & privacy

Deliberately minimal, each one justified in `AndroidManifest.xml`:

- `INTERNET` — AdMob ad loading + Google Play Billing. The experiences
  themselves need no network.
- `com.google.android.gms.permission.AD_ID` — advertising ID for AdMob
  (declared explicitly so the Play Data safety form matches the manifest).
- `com.android.vending.BILLING` — merged in automatically by the
  `in_app_purchase_android` plugin; intentionally not declared by hand.
- Nothing else: no location, contacts, storage, camera, microphone or
  notification permission.

Because ads are now part of the app, the Play Console **Data safety** form
and a public **privacy-policy URL** must declare the AdMob data collection
(advertising ID, approximate location/IP, ad interactions) and the consent
flow (UMP, bundled with `google_mobile_ads`) must be configured. Details in
`docs/MIGRATION_V4.md`.

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) — stable channel
  (developed against Flutter 3.51 / Dart 3.14.3; effective dependency floor:
  Dart ≥ 3.12 / Flutter ≥ 3.44 from `in_app_purchase` 3.3.2, and
  `google_mobile_ads` 8.0.0 needs Flutter ≥ 3.38.1, compileSdk 36, minSdk 24
  — the project's Flutter defaults already satisfy this)
- Android Studio / Android SDK with a device or emulator (Android-first;
  the Dart code itself is platform-agnostic)
- JDK 17+ for Gradle (CI uses JDK 21)
- Check your setup with `flutter doctor`

## Getting started

```bash
git clone https://github.com/jobrmustapha-design/NOVA-Relax-Studio.git
cd NOVA-Relax-Studio

flutter pub get        # fetch dependencies
flutter analyze        # static analysis (flutter_lints)
flutter test           # unit & widget tests
flutter run            # run on a connected device / emulator
```

### Building APK / AAB

```bash
flutter build apk --debug       # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release     # build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release  # build/app/outputs/bundle/release/app-release.aab
```

> ⚠️ **Release signing:** this repository contains **no keystore and no
> `key.properties`** (they are git-ignored secrets). Out of the box, the
> standard Flutter template signs `--release` builds with the **debug key**,
> which is fine for testing/sideloading but **not acceptable for Google Play**.
> Before any store submission, create your own upload keystore, keep it (and
> its passwords) outside the repo, and configure `android/key.properties`
> locally / via CI secrets. See `docs/MIGRATION_V4.md`.

Continuous integration (`.github/workflows/build.yml`, Flutter stable +
JDK 21) runs `pub get`, `analyze`, `test` (130 tests), then builds the debug
APK, the minified release APK and the release AAB (both debug-key signed, as
noted above) on every push to `main` (and on manual dispatch). Artifacts are
published to the **`v4.0.2-test`** GitHub Release for direct download on a
test device. A second CI job then **installs and launches the exact minified
release APK on an emulator** (process alive after 25 s, logcat without
`FATAL EXCEPTION`, screenshot evidence) — mandatory since the 4.0.0/4.0.1
launch crash, see `docs/CAHIER_DES_CHARGES.md` §10. Release builds keep
WorkManager/Room classes via `android/app/proguard-rules.pro`; never remove
those rules.

## Project structure

```
lib/
  main.dart                     App entry: settings + sound, theme, RTL, routing
  business/                     V4: premium entitlements, paywall, ads policy/config
  core/
    experience.dart             The 12 ExperienceId values + catalog metadata
    l10n.dart                   EN/FR/AR strings (single source of UI text)
    settings.dart               Persisted preferences & session stats
    sound.dart                  Sound effects + haptics helpers
    nova_theme.dart             Material 3 dark/light themes, brand colors
    widgets.dart                GlassCard, PillChip, GradientOrb, SectionHeader
    motion.dart                 FadeSlideIn, PressableScale, page transitions
  experiences/
    experience_shell.dart       Shared scaffold for every experience
    exp_liquid_flow.dart        …one file per experience (12 total)
    exp_zen_garden.dart
    …
  features/
    home_page.dart              Home: hero, suggestion, search, grid
    settings_page.dart          Settings screen
assets/sounds/                  Original synthesized .wav effects + ambiences
tools/generate_sounds.py        Regenerates the sound assets
test/                           Unit & widget tests
docs/CAHIER_DES_CHARGES.md      Official specification (FR)
docs/screenshots/               UI captures + emulator launch proof
docs/MIGRATION_V4.md            V4 decision record + store/AdMob checklist (FR)
docs/CONTRACT.md                Internal integration contract (V3 build)
docs/LIVRAISON.md               Delivery checklist (FR)
.github/workflows/build.yml     CI: analyze + test + APK/AAB + emulator smoke + test release
```

## Languages & offline behaviour

- UI strings live exclusively in `lib/core/l10n.dart` for **English, French
  and Arabic**; Arabic renders fully right-to-left. Experience names are
  proper nouns kept in English across languages; taglines, descriptions and
  prompts are translated.
- The core app works **offline**: no fonts are downloaded (system font with
  fallbacks), no account, no analytics. Only ads and purchases need a
  connection; in airplane mode the experiences are unchanged and ads simply
  do not load.

## Dependencies

All from pub.dev:

- `shared_preferences` — local settings/stats persistence
- `audioplayers` — local sound-effect / ambience playback
- `in_app_purchase` ^3.3.2 — NOVA Premium (Google Play Billing / StoreKit)
- `google_mobile_ads` ^8.0.0 — AdMob banner / rewarded ads (+ UMP consent)
- `cupertino_icons` — icon font
- `flutter_lints` (dev) — static analysis rules

`pubspec.lock` **is committed** on purpose: this is an application (not a
library), so builds — local and CI — resolve the exact same dependency
versions every time.

## License & publishing notes

- © Elaprint / Mustapha. All rights reserved unless a `LICENSE` file is added
  to this repository stating otherwise. The app name, branding and the
  synthesized sound assets are original works of the project.
- Store readiness (Google Play) still requires, outside this repo: a developer
  account, a real upload keystore + Play App Signing, the three Premium
  products, a real AdMob app + ad units (replacing the test IDs), store
  listing assets, a privacy-policy URL, Data safety declarations covering
  AdMob, and closed testing if the account requires it. Nothing in this
  codebase blocks those steps, but none of them are done by pushing code
  alone. Full checklist: `docs/MIGRATION_V4.md`.
