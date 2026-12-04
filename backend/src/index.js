// Fikr API — a small Cloudflare Worker that keeps the Quran Foundation client secret off the
// phone. It does NOT hand out tokens: it only answers the two questions the app needs, and
// caches the answers at the edge for a day (Quran Foundation allows storing content up to a week).
//
//   GET /health                       → { ok: true, env }
//   GET /diag                         → which login worked, granted scopes, sample endpoint statuses
//   GET /reciters                     → { reciters: [{ id, name, style }] }
//   GET /audio/:recitationId/:surah   → { recitationId, surah, audio: [{ verse, url }] }
//
// Secrets (set with `npx wrangler secret put …`, never committed):
//   QF_CLIENT_ID, QF_CLIENT_SECRET
// Vars (wrangler.toml): QF_ENV = "prelive" | "production", optional QF_SCOPE (default "content")

const HOSTS = {
  prelive: { auth: "https://prelive-oauth2.quran.foundation", api: "https://apis-prelive.quran.foundation" },
  production: { auth: "https://oauth2.quran.foundation", api: "https://apis.quran.foundation" },
};

const AUDIO_BASE = "https://verses.quran.com/";
const CACHE_SECONDS = 86_400;

// One token per Worker isolate, refreshed a minute before it expires.
let tokenCache = { token: null, expiresAt: 0, env: null, method: null, grantedScope: null };

export function hostsFor(env) {
  return HOSTS[env.QF_ENV] || HOSTS.prelive;
}

export async function getToken(env, fetchImpl = fetch, now = Date.now()) {
  const qfEnv = env.QF_ENV || "prelive";
  if (tokenCache.token && tokenCache.env === qfEnv && now < tokenCache.expiresAt) return tokenCache.token;
  if (!env.QF_CLIENT_ID || !env.QF_CLIENT_SECRET) throw new HttpError(500, "Server is missing Quran Foundation credentials");

  const id = String(env.QF_CLIENT_ID).trim();
  const secret = String(env.QF_CLIENT_SECRET).trim();
  const scope = env.QF_SCOPE === undefined ? "content" : String(env.QF_SCOPE).trim();

  // Try the documented way first (HTTP Basic + scope), then fall back to credentials in the body
  // and/or the app's default scopes — different Quran Foundation apps are set up differently.
  const attempts = [
    { basic: true, scope },
    { basic: false, scope },
    { basic: true, scope: "" },
    { basic: false, scope: "" },
  ];
  const failures = [];
  for (const attempt of attempts) {
    const form = new URLSearchParams({ grant_type: "client_credentials" });
    if (attempt.scope) form.set("scope", attempt.scope);
    const headers = { "Content-Type": "application/x-www-form-urlencoded" };
    if (attempt.basic) {
      headers.Authorization = "Basic " + btoa(`${id}:${secret}`);
    } else {
      form.set("client_id", id);
      form.set("client_secret", secret);
    }

    const response = await fetchImpl(`${hostsFor(env).auth}/oauth2/token`, { method: "POST", headers, body: form.toString() });
    if (response.ok) {
      const data = await response.json();
      if (!data.access_token) throw new HttpError(502, "Token response had no access_token");
      const lifetime = Number(data.expires_in) || 3600;
      tokenCache = {
        token: data.access_token,
        expiresAt: now + Math.max(60, lifetime - 60) * 1000,
        env: qfEnv,
        method: `${attempt.basic ? "basic" : "body"}${attempt.scope ? `+scope=${attempt.scope}` : "+default scope"}`,
        grantedScope: data.scope || null,
        earlierAttempts: failures.slice(),
      };
      return tokenCache.token;
    }

    // Quran Foundation's own reason (e.g. invalid_client, invalid_scope) — never includes the secret.
    let reason = "";
    try {
      const body = await response.json();
      reason = [body.error, body.error_description].filter(Boolean).join(": ");
    } catch { /* not JSON */ }
    failures.push(`${attempt.basic ? "basic" : "body"}${attempt.scope ? `+scope=${attempt.scope}` : ""} → ${response.status}${reason ? ` ${reason}` : ""}`);
  }
  throw new HttpError(502, `Token request failed (${qfEnv}): ${failures.join(" | ")}`);
}

export function resetTokenCache() {
  tokenCache = { token: null, expiresAt: 0, env: null, method: null, grantedScope: null };
}

/** Quran Foundation's explanation of an error response (no secrets involved). */
async function reasonOf(response) {
  try {
    const text = await response.text();
    try {
      const body = JSON.parse(text);
      return [body.error, body.message, body.error_description, body.type].filter((v) => typeof v === "string").join(": ") || text.slice(0, 200);
    } catch {
      return text.slice(0, 200);
    }
  } catch {
    return "";
  }
}

/** GET a Content API path, retrying once with a fresh token on 401. */
export async function contentGet(env, path, fetchImpl = fetch) {
  for (let attempt = 0; attempt < 2; attempt++) {
    const token = await getToken(env, fetchImpl);
    const response = await fetchImpl(`${hostsFor(env).api}/content/api/v4${path}`, {
      headers: { "x-auth-token": token, "x-client-id": String(env.QF_CLIENT_ID).trim(), Accept: "application/json" },
    });
    if (response.status === 401 && attempt === 0) {
      resetTokenCache();
      continue;
    }
    if (!response.ok) {
      const reason = await reasonOf(response);
      throw new HttpError(502, `Quran Foundation returned ${response.status} for ${path}${reason ? ` — ${reason}` : ""}`);
    }
    return response.json();
  }
  throw new HttpError(502, "Unauthorized after token refresh");
}

export function absoluteAudioURL(url) {
  if (!url) return null;
  if (url.startsWith("http://") || url.startsWith("https://")) return url.replace(/^http:/, "https:");
  if (url.startsWith("//")) return "https:" + url;
  return AUDIO_BASE + url.replace(/^\/+/, "");
}

export async function reciters(env, fetchImpl = fetch) {
  const data = await contentGet(env, "/resources/recitations?language=en", fetchImpl);
  const list = (data.recitations || []).map((r) => ({
    id: r.id,
    name: (r.translated_name && r.translated_name.name) || r.reciter_name,
    style: r.style || null,
  }));
  return { reciters: list };
}

export async function chapterAudio(env, recitationId, surah, fetchImpl = fetch) {
  const audio = [];
  let page = 1;
  for (let guard = 0; guard < 20 && page; guard++) {
    const data = await contentGet(env, `/recitations/${recitationId}/by_chapter/${surah}?per_page=50&page=${page}`, fetchImpl);
    for (const file of data.audio_files || []) {
      const verse = Number(String(file.verse_key || "").split(":")[1]);
      const url = absoluteAudioURL(file.url);
      if (verse && url) audio.push({ verse, url });
    }
    page = data.pagination && data.pagination.next_page ? data.pagination.next_page : null;
  }
  audio.sort((a, b) => a.verse - b.verse);
  return { recitationId, surah, audio };
}

/** Safe diagnostics: which login worked, granted scopes, and how sample endpoints respond. */
export async function diagnostics(env, fetchImpl = fetch) {
  const result = { env: env.QF_ENV || "prelive", hasClientId: !!env.QF_CLIENT_ID, hasClientSecret: !!env.QF_CLIENT_SECRET };
  try {
    resetTokenCache();
    await getToken(env, fetchImpl);
    result.token = { ok: true, method: tokenCache.method, grantedScope: tokenCache.grantedScope,
                     refusedAttempts: tokenCache.earlierAttempts || [] };
  } catch (error) {
    result.token = { ok: false, error: error.message };
    return result;
  }
  const probes = {
    chapters: "/chapters?language=en",
    recitations: "/resources/recitations?language=en",
    audioByChapter: "/recitations/7/by_chapter/1?per_page=1",
  };
  result.endpoints = {};
  for (const [name, path] of Object.entries(probes)) {
    const response = await fetchImpl(`${hostsFor(env).api}/content/api/v4${path}`, {
      headers: { "x-auth-token": tokenCache.token, "x-client-id": String(env.QF_CLIENT_ID).trim(), Accept: "application/json" },
    });
    result.endpoints[name] = response.ok ? { status: response.status } : { status: response.status, reason: await reasonOf(response) };
  }
  return result;
}

export class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function json(body, status = 200, cacheSeconds = 0) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": cacheSeconds ? `public, max-age=${cacheSeconds}` : "no-store",
    },
  });
}

export async function route(request, env, fetchImpl = fetch) {
  const url = new URL(request.url);
  if (request.method !== "GET") return json({ error: "Method not allowed" }, 405);

  const parts = url.pathname.split("/").filter(Boolean);
  try {
    if (parts.length === 1 && parts[0] === "health") return json({ ok: true, env: env.QF_ENV || "prelive" });
    if (parts.length === 1 && parts[0] === "diag") return json(await diagnostics(env, fetchImpl));
    if (parts.length === 1 && parts[0] === "reciters") return json(await reciters(env, fetchImpl), 200, CACHE_SECONDS);
    if (parts.length === 3 && parts[0] === "audio") {
      const recitationId = Number(parts[1]);
      const surah = Number(parts[2]);
      if (!Number.isInteger(recitationId) || recitationId < 1 || recitationId > 10_000 ||
          !Number.isInteger(surah) || surah < 1 || surah > 114) {
        return json({ error: "Bad recitation or surah" }, 400);
      }
      return json(await chapterAudio(env, recitationId, surah, fetchImpl), 200, CACHE_SECONDS);
    }
    return json({ error: "Not found" }, 404);
  } catch (error) {
    const status = error instanceof HttpError ? error.status : 500;
    return json({ error: status === 500 ? "Server error" : error.message }, status);
  }
}

export default {
  async fetch(request, env, ctx) {
    // Serve repeated questions from Cloudflare's edge cache.
    const cache = caches.default;
    const cached = request.method === "GET" ? await cache.match(request) : null;
    if (cached) return cached;

    const response = await route(request, env);
    if (response.ok && (response.headers.get("Cache-Control") || "").includes("max-age")) {
      ctx.waitUntil(cache.put(request, response.clone()));
    }
    return response;
  },
};
