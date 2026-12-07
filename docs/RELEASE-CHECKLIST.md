# Fikr release checklist

Work through this before submitting a build for review. Anything with a key or secret is done by you, in Terminal or in the provider's console: never paste a key into chat, code or a document.

## 1. Quran Foundation keys (do this first)

The keys live only as Cloudflare Worker secrets (`backend/`), never in the app or the repo.

**Rotate the pre-live keys**
1. In the Quran Foundation developer console, open the Fikr app and regenerate the **client secret** (and the client ID if the console offers it).
2. In Terminal:
   ```bash
   cd ~/fikr-app/backend
   ```
   ```bash
   npx wrangler secret put QF_CLIENT_ID
   ```
   ```bash
   npx wrangler secret put QF_CLIENT_SECRET
   ```
   Paste each value when Terminal asks.
3. ```bash
   npx wrangler deploy
   ```
4. Open `https://fikr-api.fikrapp.workers.dev/reciters` in a browser. You should see a list of reciters.

**Switch to live (production) keys**
1. Request production access in the Quran Foundation console and wait for approval.
2. Set the **production** client ID and secret with the same two `wrangler secret put` commands.
3. In `backend/wrangler.toml`, change `QF_ENV = "prelive"` to `QF_ENV = "production"`.
4. `npx wrangler deploy`, then check `/health` shows `"env":"production"` and `/reciters` still lists reciters.
5. Pre-live and production keys don't work with each other, so do steps 2 to 4 together.

## 2. Other keys and IDs

- **RevenueCat:** Release builds use the public Apple key `appl_…` (set in `ios/project.yml`). It's public by design. Never ship the `test_…` key. Never share the secret `sk_…` key.
- **TelemetryDeck (optional):** create an app at telemetrydeck.com, put its app ID in `TELEMETRYDECK_APP_ID` in `ios/project.yml`, run `xcodegen generate`. Empty means nothing is sent.
  - If you turn it on, update App Store Connect → App Privacy: "Usage Data · Product Interaction", not linked to identity, not used for tracking.

## 3. Check on a real iPhone (TestFlight)

- [ ] Streak widget on the Home Screen and Lock Screen; it turns gold after Maghrib if today is unread
- [ ] Siri: "Read today's ayah in Fikr" and "What's my streak in Fikr"
- [ ] The pause screen shows "Day N+1 is waiting" / "Day N ✓" (needs Screen Time on)
- [ ] Reminders arrive (morning anchor, 9 pm streak saver, Friday 10 am Al-Kahf)
- [ ] Friday: the Al-Kahf card on Home, and it counts after 100 ayat
- [ ] Dark mode on every screen (Settings → Display → Dark)
- [ ] Ramadan Live Activity: Settings → Ramadan → Always on, with Plus and a location set
- [ ] A purchase and a restore with a sandbox account

## 4. Submit

Ask Claude to prepare the build, but submitting for review is your decision: Claude won't submit without asking.
