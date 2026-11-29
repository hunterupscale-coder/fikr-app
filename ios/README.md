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

## Prayer-time pauses
- Settings › Prayer times: location (one-off, rounded to ~1 km, stays on device), calculation method, Hanafi Asr, pause length (15–45 min), which prayers.
- Times are calculated on the phone with [Adhan](https://github.com/batoulapps/adhan-swift) (MIT). Each enabled prayer gets a repeating `DeviceActivitySchedule`; because times drift daily, the monitor extension reschedules at midnight and the app on every launch.
- During a prayer window the shield reads "It's time for Dhuhr" with **I've prayed** (honour system) / Not now. "I've prayed" is remembered for the day so the pause doesn't restart.
- Uses 5 of the 20 DeviceActivity schedules iOS allows per app (plus daily + unlock window).

## Ramadan mode
- Settings › Ramadan: Automatic (Umm al-Qura calendar) / Always on / Off, a ±2-day Hijri adjustment for local moon sighting, and the **Ramadan khatm** (default on, 10 ayat per pause, adjustable 3–40).
- During Ramadan: each pause continues the khatm; Home shows "Ramadan Mubarak · Day N of 30", an iftar/suhoor countdown (from the prayer-time location), the juz-of-the-day goal with a gentle ahead/on-track/behind line, and "seek Laylat al-Qadr" in the last ten nights. The shield subtitle reads "Ramadan N · <reference>".
- If the user reads daily ayat instead of a khatm, Ramadan passages rotate (2:183, 2:185, 2:186, 97:1–5).
- 60 days before Ramadan, Home shows a countdown card.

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
- [ ] Create the Plus products in App Store Connect: `fikr.plus.yearly` (7-day trial), `fikr.plus.monthly`, `fikr.plus.lifetime`.
- [ ] Set `AppConfig.supportEmail` in `Features/Paywall/PaywallView.swift`.
- [ ] Privacy nutrition label: "Data Not Collected".
- [ ] Privacy policy + terms URLs.

## Not built yet (next iterations)
 recitation audio (Quran Foundation API via a small token proxy), tafsir, widgets, more languages, Arabic UI (RTL), local `.storekit` file for testing purchases, unit/UI tests.
