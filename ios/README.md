# Fikr — iOS app

SwiftUI app + three Screen Time extensions. iOS 16+. Requires Xcode 16+ (the Adhan package uses Swift tools 6.0).

```
ios/
  project.yml                 XcodeGen spec (generates Fikr.xcodeproj)
  Shared/                     Compiled into the app AND every extension
    SharedStore.swift         App Group settings (selection, mode, today's reference, completed days)
    ShieldController.swift    Applies/removes the pause + DeviceActivity schedules
    ReadReminder.swift        Notification that links the pause screen to the reader
    Brand.swift               Brand colours
  Fikr/                   The app
    App/                      Entry point, root routing, notification handling
    Core/                     AppModel (state), QuranContent, StoreManager (StoreKit 2)
    Design/                   Theme (colours, fonts) and shared components
    Features/                 Onboarding, Home, Reader (+ reflection), Paywall, Settings
    Resources/                daily_portions.json, fonts (OFL), asset catalog + app icon
  ShieldConfiguration/        The pause screen shown over a chosen app
  ShieldAction/               Handles the pause screen's two buttons
  DeviceActivityMonitor/      Re-applies the pause each day and after a Gentle-mode window
  PrayerTimes/                Prayer-time calculation (Adhan, MIT) + scheduling; app + monitor only
  scripts/make_icon.py        Regenerates the app icon from the brand mark
  scripts/build_quran_content.py  Rebuilds the bundled Quran files (see Fikr/Resources/Quran/SOURCES.md)
```

## How the pause works
1. Onboarding asks for Screen Time permission (`AuthorizationCenter`, `.individual`) and the user picks apps with Apple's `FamilyActivityPicker`. We only ever get opaque tokens, never app names or usage.
2. `ShieldController` applies a shield to those tokens in a named `ManagedSettingsStore`.
3. Opening a chosen app shows our **ShieldConfiguration** (title, today's reference, "Read today's ayah" / "Not now").
4. "Read today's ayah" → **ShieldAction** posts a local notification → tapping it opens the **Reader**. (Apple doesn't let a shield open an app directly.)
5. Reading time only counts while the reader is on screen, and the user must scroll to the end.
6. After reflecting:
   - **Gentle**: apps open for 15 minutes (`DeviceActivitySchedule`), then **DeviceActivityMonitor** re-applies the pause.
   - **Firm**: apps open for the rest of the day; the daily schedule re-applies the pause at midnight.

## How pausing works (PauseEngine)
One rule decides whether the chosen apps are paused, recomputed from facts every time (`Shared/ShieldController.swift`):
1. Inside a prayer window not marked "I've prayed" → **paused** ("It's time for Dhuhr").
2. Gentle-mode unlock still running (`unlockUntil`) → open.
3. Firm mode and today's reading done → open.
4. Otherwise → **paused** (read today's ayah first).

Triggers that re-apply the rule: app opened, any setting change, reading finished, "I've prayed" (in app or on the shield), and **one-off DeviceActivity wake-ups at the exact moments** something changes (each prayer window's start and end for today + tomorrow, and the unlock end). A repeating midnight schedule recalculates prayer windows and refills the wake-ups; opening the app does the same. Errors are recorded, not swallowed.

Settings › **Pause status & diagnostics** shows the current state, prayer windows (with ✓ when prayed), scheduled wake-ups, recent decisions and errors, plus a "Repair pause now" button.

## Prayer-time pauses
- Settings › Prayer times: location (one-off, rounded to ~1 km, stays on device), calculation method, Hanafi Asr, pause length (15–45 min), which prayers.
- Times are calculated on the phone with [Adhan](https://github.com/batoulapps/adhan-swift) (MIT) in the app and the monitor extension, and stored as windows so the shield extensions can read them.
- "I've prayed" ends that prayer's pause for its window only; the next prayer pauses again.

## Translations
English (Pickthall), Urdu, Bengali, Indonesian, Turkish, French, German, Hindi, Persian, Portuguese, and Arabic Tafsir al-Muyassar. Defaults to the phone's language; change in Settings › Reading or the book icon in the Quran reader. See `Fikr/Resources/Quran/SOURCES.md` for sources and licence checks.

## Ramadan mode
- Settings › Ramadan: Automatic (Umm al-Qura calendar) / Always on / Off, a ±2-day Hijri adjustment for local moon sighting, and the **Ramadan khatm** (default on, 10 ayat per pause, adjustable 3–40).
- During Ramadan: each pause continues the khatm; Home shows "Ramadan Mubarak · Day N of 30", an iftar/suhoor countdown (from the prayer-time location), the juz-of-the-day goal with a gentle ahead/on-track/behind line, and "seek Laylat al-Qadr" in the last ten nights. The shield subtitle reads "Ramadan N · <reference>".
- If the user reads daily ayat instead of a khatm, Ramadan passages rotate (2:183, 2:185, 2:186, 97:1–5).
- 60 days before Ramadan, Home shows a countdown card.

## Purchases (RevenueCat)
`Core/StoreManager.swift` uses the RevenueCat SDK (`purchases-ios-spm` 5.103.2) when `REVENUECAT_API_KEY` is set in `project.yml`, otherwise plain StoreKit 2. The Quran is never behind Plus.

Setup:
1. App Store Connect › your app › Subscriptions: create group "Fikr Plus" with `fikr.plus.yearly` (7-day free trial) and `fikr.plus.monthly`; In-App Purchases: non-consumable `fikr.plus.lifetime`. Fill in price, display name and review screenshot.
2. App Store Connect › Users and Access › Integrations › **In-App Purchase** key: generate, download the `.p8` (once only).
3. RevenueCat dashboard: new project "Fikr" › add App Store app with bundle ID `com.fikrapp.app` › upload the In-App Purchase key (`.p8`, Key ID, Issuer ID) › paste the App-Specific Shared Secret if asked.
4. RevenueCat › Products: import the three products. › Entitlements: create **`plus`** and attach all three. › Offerings: make the **default** (current) offering with Annual, Monthly and Lifetime packages.
5. RevenueCat › API keys: copy the **public Apple SDK key** (`appl_…`) into the **Release** `REVENUECAT_API_KEY` in `project.yml`, then `xcodegen generate`. Debug builds use the RevenueCat **Test Store** key (`test_…`) so purchases can be tested without App Store products; plans are matched by package type (Annual / Monthly / Lifetime). (The public SDK key is designed to ship inside apps. Never put the secret `sk_…` key in the app.)
6. Test with a Sandbox tester (App Store Connect › Users and Access › Sandbox) on a real device.

Privacy label: with RevenueCat, declare **Purchases → Purchase History** and **Identifiers → User ID** (RevenueCat's anonymous app user ID), both *not linked for tracking*. "Data Not Collected" no longer applies.

## Run it on a Mac
Requirements: a Mac with Xcode 15 or later, an Apple Developer account, and a real iPhone (Screen Time shields don't work in the Simulator).

1. Install XcodeGen:
   ```bash
   brew install xcodegen
   ```
2. Generate the project (from the `ios/` folder):
   ```bash
   xcodegen generate
   ```
3. Open it:
   ```bash
   open Fikr.xcodeproj
   ```
4. In each of the 4 targets → *Signing & Capabilities*: choose your Team. If the bundle IDs `com.fikrapp.app…` are taken, change the prefix in `project.yml` and the App Group `group.com.fikrapp.app` in `project.yml` **and** `Shared/SharedStore.swift`.
5. Run on your iPhone. Family Controls works in development builds without Apple's approval.

## Before App Store submission
- [ ] **Request the Family Controls (Distribution) entitlement** for the app *and* all three extension bundle IDs: https://developer.apple.com/contact/request/family-controls-distribution — do this first, approval can take weeks.
- [ ] Replace `Resources/daily_portions.json` (sample content) with text generated from Tanzil (verbatim) and licensed translations; have a qualified reviewer check it.
- [ ] Create the Plus products and RevenueCat project (see Purchases above) and set `REVENUECAT_API_KEY`.
- [ ] Set `AppConfig.supportEmail` in `Features/Paywall/PaywallView.swift`.
- [ ] Privacy nutrition label: Purchase History + User ID (for RevenueCat), not used for tracking; nothing else collected.
- [ ] Privacy policy + terms URLs.

## Not built yet (next iterations)
 recitation audio (Quran Foundation API via a small token proxy), tafsir, widgets, more languages, Arabic UI (RTL), unit/UI tests.
