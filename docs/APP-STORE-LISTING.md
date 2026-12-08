# Fikr 1.0 — App Store Connect listing (draft)

Paste into App Store Connect › Fikr › iOS App › 1.0. Nothing here is a secret.

## App information
- **Name:** Fikr
- **Subtitle (≤30):** Quran before the scroll
- **Primary category:** Lifestyle
- **Secondary category:** Reference
- **Age rating:** answer "None" to every content question (no violence, mature themes, gambling, unrestricted web access, user-generated content or chat). Expected result: 4+.

## Keywords (99 of 100 characters)
```
muslim,islam,ayah,screen time,app blocker,prayer times,salah,digital detox,focus,deen,habit,journal
```
("Fikr", "Quran" and "scroll" are already in the name and subtitle, so they aren't repeated.)

## Promotional text (optional, ≤170)
Choose the apps that pull you in. Fikr pauses them until you've read today's ayah — then they're yours again.

## Description
```
Fikr puts a moment of Quran between you and the scroll.

Choose the apps you open without thinking — Instagram, TikTok, YouTube, anything. When you open one, Fikr pauses it and invites you to read today's ayah first: the Arabic, its meaning in your language, and "what's in it for you", a short reflection on how it speaks to your day. Read it, and the app opens. You're always in control: change your choices or switch pausing off at any time.

THE QURAN, ALWAYS FREE
• All 114 surahs in Arabic (Uthmani script)
• Translations in 11 languages
• An ayah for you every day, with its meaning and a reflection

FREE FOR EVERYONE
• Pause the apps you choose until you've read
• Prayer-time pauses: your chosen apps pause at the five daily prayers, with times calculated on your phone
• A daily streak, with grace days so one missed day doesn't erase your progress
• Journal: keep your reflections on what you read
• Gentle reminders, and Surah Al-Kahf on Fridays
• Challenges to build the habit
• The streak widget

FIKR PLUS
• Ramadan mode: a 30-day khatm plan, iftar and suhoor times, and a Lock Screen countdown
• Keep apps open for 1 hour, 2 hours or the rest of the day after reading
• Take a break when you need one
• Recitation audio
• Ayah widgets for the Home Screen and Lock Screen

Plus is available monthly, yearly (with a 7-day free trial) or as a one-time lifetime purchase. If you can't afford it, email hello@jiqmedia.com and we'll give you Plus for free — no questions asked.

PRIVATE BY DESIGN
Your Screen Time choices stay on your phone. Fikr has no ads, no tracking and no account to create.

Subscriptions renew automatically unless cancelled at least 24 hours before the end of the current period. Manage or cancel in your Apple ID settings.
```

## URLs
- **Support URL:** _not set up yet — needed_
- **Privacy policy URL:** _not set up yet — needed_
- **Marketing URL (optional):** —

## App Privacy (nutrition label)
RevenueCat is in the Release build, so "Data Not Collected" does not apply:
- **Purchases › Purchase History** — App Functionality; not linked to identity; not used for tracking
- **Identifiers › User ID** (RevenueCat anonymous app user ID) — App Functionality; not linked to identity; not used for tracking
- Nothing else. TelemetryDeck is off (`TELEMETRYDECK_APP_ID` empty); location is used once on device for prayer times and never sent.

## In-app purchases (attach to 1.0)
| Product ID | Type | Price | Display name | Description (≤45) |
|---|---|---|---|---|
| fikr.plus.monthly | Auto-renewable (group "Fikr Plus") | $3.99 | Fikr Plus Monthly | All Plus tools, billed monthly |
| fikr.plus.yearly | Auto-renewable (group "Fikr Plus"), 7-day free trial | $24.99 | Fikr Plus Yearly | All Plus tools, billed yearly |
| fikr.plus.lifetime | Non-consumable | $49.99 | Fikr Plus Lifetime | All Plus tools, pay once |

Review screenshot for each: the paywall screen (Settings › Fikr Plus).

## App Review notes
```
Fikr helps people reduce compulsive social-media use by placing a short Quran reading before the apps they choose.

Screen Time / Family Controls: Fikr uses FamilyControls with individual authorization (the user manages their own device). The user picks apps with FamilyActivityPicker. When they open a chosen app, a ManagedSettings shield (our ShieldConfiguration and ShieldAction extensions) invites them to read today's ayah; after reading, the app opens. A DeviceActivityMonitor extension re-applies the pause each day, after the short unlock window, and at the five daily prayer times (calculated on the device). The user can change or remove the selection at any time.

Privacy: all Screen Time data stays on the device. Nothing about the apps chosen, reading or reflections leaves the phone. Purchases go through RevenueCat (anonymous ID and purchase history only). No analytics, ads or tracking.

No login is needed.

How to test (Screen Time requires a real device):
1. Open Fikr and go through onboarding.
2. Allow Screen Time access and notifications, and choose one or more apps (e.g. any installed app).
3. Leave Fikr and open a chosen app: the Fikr shield appears.
4. Tap "Read today's ayah". Apple does not let a shield open an app directly, so Fikr posts a notification ("Today's ayah is ready"); tap it to open the reader.
5. Read the passage and finish it: the chosen app is unlocked.
Plus: Settings › Fikr Plus shows the paywall; sandbox purchase and Restore work there.
```

## Export compliance
`ITSAppUsesNonExemptEncryption = false` is set in Info.plist (standard HTTPS only), so App Store Connect won't ask per build.
