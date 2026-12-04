# Fikr API (Cloudflare Worker)

A tiny server that keeps the **Quran Foundation client secret off the phone**. It doesn't hand out tokens; it answers only:

| Request | Returns |
|---|---|
| `GET /health` | `{ ok, env }` |
| `GET /reciters` | `{ reciters: [{ id, name, style }] }` |
| `GET /audio/{recitationId}/{surah}` | `{ audio: [{ verse, url }] }` — per-ayah MP3 URLs |

Answers are cached at Cloudflare's edge for 24 hours (Quran Foundation allows storing content up to a week). Audio files stream from Quran Foundation's public audio CDN.

## Deploy (one time, ~10 minutes, on your Mac)

1. Create a free account at https://dash.cloudflare.com/sign-up
2. In Terminal:
   ```bash
   cd ~/fikr-app && git pull && cd backend
   ```
   ```bash
   npx wrangler login
   ```
   (opens your browser — approve)
3. Add your Quran Foundation **pre-live** credentials as secrets. Each command asks you to paste the value **into Terminal** — never into chat or code:
   ```bash
   npx wrangler secret put QF_CLIENT_ID
   ```
   ```bash
   npx wrangler secret put QF_CLIENT_SECRET
   ```
4. Deploy:
   ```bash
   npx wrangler deploy
   ```
   It prints your URL, like `https://fikr-api.<your-subdomain>.workers.dev`.
5. Check it works — open `https://fikr-api.<your-subdomain>.workers.dev/reciters` in a browser: you should see a list of reciters.
6. Put that URL into `ios/project.yml` → `FIKR_API_URL`, then `xcodegen generate` (or send the URL to Claude to do it).

## Going to production
When Quran Foundation approves production access: set the **production** client ID/secret with the same two `secret put` commands, change `QF_ENV = "production"` in `wrangler.toml`, and `npx wrangler deploy` again. (Pre-live tokens don't work on production and vice versa.)

## Tests
```bash
npm test
```
Runs without network or dependencies; Quran Foundation is mocked.
