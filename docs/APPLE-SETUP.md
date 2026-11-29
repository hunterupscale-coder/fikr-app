# Apple setup for Fikr

## 1. Apple Developer › Certificates, IDs & Profiles › Identifiers

### App Group
- Type: **App Groups**
- Description: `Fikr`
- Identifier: `group.com.fikrapp.app`

### App IDs (type **App IDs › App**, **Explicit** bundle ID)

| Description | Bundle ID |
|---|---|
| Fikr | `com.fikrapp.app` |
| Fikr Shield | `com.fikrapp.app.ShieldConfiguration` |
| Fikr Shield Action | `com.fikrapp.app.ShieldAction` |
| Fikr Monitor | `com.fikrapp.app.DeviceActivityMonitor` |

Capabilities for **each** of the four:
- **App Groups** → assign `group.com.fikrapp.app`
- **Family Controls (Development)**

If `com.fikrapp.app` is already taken, pick another prefix and update `ios/project.yml` and `AppGroup.id` in `ios/Shared/SharedStore.swift`.

## 2. Family Controls (Distribution) request

Form: https://developer.apple.com/contact/request/family-controls-distribution
Submit for the app **and** the three extension bundle IDs above (one request per bundle ID if the form asks for a single ID).

**App name:** Fikr

**Description to paste:**

> Fikr is a digital-wellbeing app for Muslims that helps people reduce compulsive social-media use. The user chooses apps with FamilyActivityPicker; when they open one, a ManagedSettings shield invites them to pause and read a short Quran passage with translation and a reflection question before continuing. The user is always in control: they can change or remove the selection at any time, and a "Not now" option is always available. Optionally, the user can also pause their chosen apps at the five daily prayer times, which are calculated on the device.
>
> We use FamilyControls with individual authorization (the user manages their own device), ManagedSettings to shield the user-selected apps, a ShieldConfiguration and ShieldAction extension for the pause screen, and a DeviceActivityMonitor extension to re-apply the pause at the start of each day, after a short unlock window, and at prayer times.
>
> Privacy: all Screen Time data stays on device. The app has no advertising or analytics SDKs and does not track users. Application tokens are stored only in the app's App Group container. Purchases are handled by RevenueCat (anonymous ID, purchase history only).

## 3. App Store Connect + RevenueCat
See `ios/README.md` › Purchases.
