# Fikr — Android app

Kotlin + Jetpack Compose, Android 8.0+ (minSdk 26, targetSdk 35). Same content, design, server (`backend/`) and RevenueCat setup as the iOS app. The Quran files are **shared** with iOS (`ios/Fikr/Resources/Quran` is the assets folder).

## How pausing works on Android
Android has no Screen Time API, so:
1. **Usage access** — `AppMonitorService` (a low-priority foreground service) checks which app is in front, only while the screen is on.
2. **Display over other apps** — when a chosen app opens and `PauseEngine` says "paused", it shows `PauseActivity` over it ("Pause before you scroll" / "It's time for Dhuhr").
3. `PauseEngine` is the same rule as iOS: prayer window not yet prayed → paused; unlock/break running → open; Firm + today's reading done → open; otherwise paused.
4. Prayer windows (today + tomorrow) are recalculated daily on the phone with Adhan (MIT). No wake-up schedules are needed: the rule is evaluated whenever a chosen app opens.

Users grant both permissions in onboarding; Settings › Permissions shows their status. Some phone makers kill background services — Settings links to battery settings.

## Build
- **On GitHub:** every push builds `assembleDebug` (Actions › *Android build*); the APK is attached to the run as `fikr-debug-apk`. Install it on a phone to test.
- **On your Mac:** install Android Studio, open the `android/` folder, press Run.

## Keys
- `FIKR_API_URL` and `REVENUECAT_API_KEY` are `buildConfigField`s in `app/build.gradle.kts`.
- Debug uses the RevenueCat **Test Store** key; **release needs the Google Play key (`goog_…`)**.

## Before Google Play
- [ ] Google Play Console account ($25 one-time), app `com.fikrapp.app`.
- [ ] Products `fikr.plus.monthly` ($3.99), `fikr.plus.yearly` ($24.99, 7-day free trial), `fikr.plus.lifetime` ($49.99, one-time) in Play Console; connect Google Play to RevenueCat (service-account JSON) and attach them to entitlement `plus` / offering `default`; put the `goog_` key in release.
- [ ] Signing key (Play App Signing) and a release build (`./gradlew bundleRelease`).
- [ ] Play policy declarations: **Usage access** (core feature: digital wellbeing), **Display over other apps**, **foreground service type `specialUse`** (description is in the manifest), plus the Data safety form (no data collected except purchases via RevenueCat).
- [ ] Privacy policy URL, store listing, screenshots.

## Same as iOS
Streak with grace days, make-up and excused pauses · completion moment and milestones · reflect step
with your own words saved to the Journal · daily goal ring · challenges (40 days, Shawwal, Dhul Hijjah,
7-day return) · Kahf Fridays · Hijri date · continue reading and bookmarks (long-press an ayah) ·
reminders after Fajr/Isha or at a set time, an evening streak saver and Al-Kahf on Fridays · streak
on the pause screen · dark mode · the reworked paywall with free Plus on request.

Android equivalents: the Ramadan Live Activity is an ongoing countdown notification; Siri shortcuts
are app shortcuts (long-press the icon: today's ayah, Al-Kahf, Journal); the streak widget and the
ayah widget are Glance widgets.

## Not built yet (vs iOS)
- Analytics (off on Android until decided).
- Recitation keeps playing only while Fikr is open (no background media session yet).
