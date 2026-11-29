# Tadabbur — iOS app

SwiftUI app + three Screen Time extensions. iOS 16+.

```
ios/
  project.yml                 XcodeGen spec (generates Tadabbur.xcodeproj)
  Shared/                     Compiled into the app AND every extension
    SharedStore.swift         App Group settings (selection, mode, today's reference, completed days)
    ShieldController.swift    Applies/removes the pause + DeviceActivity schedules
    ReadReminder.swift        Notification that links the pause screen to the reader
    Brand.swift               Brand colours
  Tadabbur/                   The app
    App/                      Entry point, root routing, notification handling
    Core/                     AppModel (state), QuranContent, StoreManager (StoreKit 2)
    Design/                   Theme (colours, fonts) and shared components
    Features/                 Onboarding, Home, Reader (+ reflection), Paywall, Settings
    Resources/                daily_portions.json, fonts (OFL), asset catalog + app icon
  ShieldConfiguration/        The pause screen shown over a chosen app
  ShieldAction/               Handles the pause screen's two buttons
  DeviceActivityMonitor/      Re-applies the pause each day and after a Gentle-mode window
  scripts/make_icon.py        Regenerates the app icon from the brand mark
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
   open Tadabbur.xcodeproj
   ```
4. In each of the 4 targets → *Signing & Capabilities*: choose your Team. If the bundle IDs `com.tadabbur.app…` are taken, change the prefix in `project.yml` and the App Group `group.com.tadabbur.app` in `project.yml` **and** `Shared/SharedStore.swift`.
5. Run on your iPhone. Family Controls works in development builds without Apple's approval.

## Before App Store submission
- [ ] **Request the Family Controls (Distribution) entitlement** for the app *and* all three extension bundle IDs: https://developer.apple.com/contact/request/family-controls-distribution — do this first, approval can take weeks.
- [ ] Replace `Resources/daily_portions.json` (sample content) with text generated from Tanzil (verbatim) and licensed translations; have a qualified reviewer check it.
- [ ] Create the Plus products in App Store Connect: `tadabbur.plus.yearly` (7-day trial), `tadabbur.plus.monthly`, `tadabbur.plus.lifetime`.
- [ ] Set `AppConfig.supportEmail` in `Features/Paywall/PaywallView.swift`.
- [ ] Privacy nutrition label: "Data Not Collected".
- [ ] Privacy policy + terms URLs.

## Not built yet (next iterations)
Salah-time pauses, Ramadan mode, recitation audio (Quran Foundation API via a small token proxy), tafsir, widgets, more languages, Arabic UI (RTL), local `.storekit` file for testing purchases, unit/UI tests.
