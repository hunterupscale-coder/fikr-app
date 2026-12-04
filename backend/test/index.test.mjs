// Run: cd backend && npm test   (no dependencies; Quran Foundation is mocked)
import test from "node:test";
import assert from "node:assert/strict";
import { route, resetTokenCache, absoluteAudioURL } from "../src/index.js";

const env = { QF_ENV: "prelive", QF_CLIENT_ID: "client-123", QF_CLIENT_SECRET: "secret-xyz" };

function mockQF({ unauthorizedOnce = false } = {}) {
  const calls = [];
  let sent401 = false;
  const fetchImpl = async (url, init = {}) => {
    calls.push({ url, init });
    if (url.endsWith("/oauth2/token")) {
      return new Response(JSON.stringify({ access_token: `tok-${calls.length}`, expires_in: 3600 }), { status: 200 });
    }
    if (unauthorizedOnce && !sent401) {
      sent401 = true;
      return new Response("{}", { status: 401 });
    }
    if (url.includes("/resources/recitations")) {
      return new Response(JSON.stringify({ recitations: [
        { id: 7, reciter_name: "Mishari Rashid al-`Afasy", style: null, translated_name: { name: "Mishari Rashid al-`Afasy" } },
        { id: 1, reciter_name: "AbdulBaset AbdulSamad", style: "Mujawwad" },
      ] }), { status: 200 });
    }
    if (url.includes("/by_chapter/1?")) {
      const page = new URL(url).searchParams.get("page");
      const body = page === "1"
        ? { audio_files: [{ verse_key: "1:2", url: "Alafasy/mp3/001002.mp3" }, { verse_key: "1:1", url: "//mirrors.quranicaudio.com/x/001001.mp3" }],
            pagination: { next_page: 2 } }
        : { audio_files: [{ verse_key: "1:3", url: "https://verses.quran.com/Alafasy/mp3/001003.mp3" }], pagination: { next_page: null } };
      return new Response(JSON.stringify(body), { status: 200 });
    }
    return new Response("{}", { status: 404 });
  };
  return { fetchImpl, calls };
}

const get = (path) => new Request(`https://fikr-api.example.workers.dev${path}`);

test("token request uses Basic auth, client_credentials and content scope", async () => {
  resetTokenCache();
  const { fetchImpl, calls } = mockQF();
  await route(get("/reciters"), env, fetchImpl);
  const token = calls.find((c) => c.url.endsWith("/oauth2/token"));
  assert.equal(token.url, "https://prelive-oauth2.quran.foundation/oauth2/token");
  assert.equal(token.init.headers.Authorization, "Basic " + btoa("client-123:secret-xyz"));
  assert.equal(token.init.body, "grant_type=client_credentials&scope=content");
  const api = calls.find((c) => c.url.includes("/content/api/v4/resources/recitations"));
  assert.ok(api.url.startsWith("https://apis-prelive.quran.foundation/content/api/v4/"));
  assert.equal(api.init.headers["x-client-id"], "client-123");
  assert.ok(api.init.headers["x-auth-token"].startsWith("tok-"));
});

test("reciters are simplified for the app", async () => {
  resetTokenCache();
  const { fetchImpl } = mockQF();
  const body = await (await route(get("/reciters"), env, fetchImpl)).json();
  assert.deepEqual(body.reciters[0], { id: 7, name: "Mishari Rashid al-`Afasy", style: null });
  assert.equal(body.reciters[1].style, "Mujawwad");
});

test("chapter audio follows pagination, sorts verses and makes URLs absolute", async () => {
  resetTokenCache();
  const { fetchImpl } = mockQF();
  const body = await (await route(get("/audio/7/1"), env, fetchImpl)).json();
  assert.deepEqual(body.audio.map((a) => a.verse), [1, 2, 3]);
  assert.equal(body.audio[0].url, "https://mirrors.quranicaudio.com/x/001001.mp3");
  assert.equal(body.audio[1].url, "https://verses.quran.com/Alafasy/mp3/001002.mp3");
  assert.equal(body.audio[2].url, "https://verses.quran.com/Alafasy/mp3/001003.mp3");
});

test("a 401 refreshes the token once and retries", async () => {
  resetTokenCache();
  const { fetchImpl, calls } = mockQF({ unauthorizedOnce: true });
  const response = await route(get("/reciters"), env, fetchImpl);
  assert.equal(response.status, 200);
  assert.equal(calls.filter((c) => c.url.endsWith("/oauth2/token")).length, 2);
});

test("token is reused between requests", async () => {
  resetTokenCache();
  const { fetchImpl, calls } = mockQF();
  await route(get("/reciters"), env, fetchImpl);
  await route(get("/reciters"), env, fetchImpl);
  assert.equal(calls.filter((c) => c.url.endsWith("/oauth2/token")).length, 1);
});

test("rejects bad input and other methods, never leaks the secret", async () => {
  resetTokenCache();
  const { fetchImpl } = mockQF();
  assert.equal((await route(get("/audio/7/115"), env, fetchImpl)).status, 400);
  assert.equal((await route(get("/audio/abc/1"), env, fetchImpl)).status, 400);
  assert.equal((await route(get("/token"), env, fetchImpl)).status, 404);
  const post = new Request("https://x/reciters", { method: "POST" });
  assert.equal((await route(post, env, fetchImpl)).status, 405);
  const text = await (await route(get("/reciters"), env, fetchImpl)).text();
  assert.ok(!text.includes("secret-xyz"));
});

test("missing credentials give a clear server error", async () => {
  resetTokenCache();
  const { fetchImpl } = mockQF();
  const response = await route(get("/reciters"), { QF_ENV: "prelive" }, fetchImpl);
  assert.equal(response.status, 500);
});

test("production env uses production hosts", async () => {
  resetTokenCache();
  const { fetchImpl, calls } = mockQF();
  await route(get("/reciters"), { ...env, QF_ENV: "production" }, fetchImpl);
  assert.ok(calls.some((c) => c.url === "https://oauth2.quran.foundation/oauth2/token"));
  assert.ok(calls.some((c) => c.url.startsWith("https://apis.quran.foundation/content/api/v4/")));
});

test("absoluteAudioURL handles relative, protocol-relative and http", () => {
  assert.equal(absoluteAudioURL("a/b.mp3"), "https://verses.quran.com/a/b.mp3");
  assert.equal(absoluteAudioURL("/a/b.mp3"), "https://verses.quran.com/a/b.mp3");
  assert.equal(absoluteAudioURL("http://x.com/a.mp3"), "https://x.com/a.mp3");
});

test("falls back to body credentials and default scope, and reports Quran Foundation's reason", async () => {
  resetTokenCache();
  const calls = [];
  const fetchImpl = async (url, init = {}) => {
    calls.push({ url, init });
    if (url.endsWith("/oauth2/token")) {
      const body = new URLSearchParams(init.body);
      // Only accepts credentials in the body and no scope.
      if (!init.headers.Authorization && !body.has("scope") && body.get("client_secret") === "secret-xyz") {
        return new Response(JSON.stringify({ access_token: "ok", expires_in: 3600 }), { status: 200 });
      }
      return new Response(JSON.stringify({ error: "invalid_client", error_description: "Client authentication failed" }), { status: 401 });
    }
    return new Response(JSON.stringify({ recitations: [] }), { status: 200 });
  };
  const response = await route(get("/reciters"), env, fetchImpl);
  assert.equal(response.status, 200);
  assert.equal(calls.filter((c) => c.url.endsWith("/oauth2/token")).length, 4);
});

test("when every token attempt fails, the error explains why without the secret", async () => {
  resetTokenCache();
  const fetchImpl = async (url) => url.endsWith("/oauth2/token")
    ? new Response(JSON.stringify({ error: "invalid_client" }), { status: 401 })
    : new Response("{}", { status: 200 });
  const response = await route(get("/reciters"), env, fetchImpl);
  const body = await response.json();
  assert.equal(response.status, 502);
  assert.match(body.error, /invalid_client/);
  assert.match(body.error, /prelive/);
  assert.ok(!body.error.includes("secret-xyz"));
});

test("trims stray spaces around pasted credentials", async () => {
  resetTokenCache();
  const { fetchImpl, calls } = mockQF();
  await route(get("/reciters"), { ...env, QF_CLIENT_ID: " client-123 ", QF_CLIENT_SECRET: "secret-xyz\n" }, fetchImpl);
  const token = calls.find((c) => c.url.endsWith("/oauth2/token"));
  assert.equal(token.init.headers.Authorization, "Basic " + btoa("client-123:secret-xyz"));
});

test("diag reports token method, scopes and endpoint reasons without secrets", async () => {
  resetTokenCache();
  const fetchImpl = async (url) => {
    if (url.endsWith("/oauth2/token")) return new Response(JSON.stringify({ access_token: "t", expires_in: 3600, scope: "content.quran.read" }), { status: 200 });
    if (url.includes("/chapters")) return new Response("{}", { status: 200 });
    return new Response(JSON.stringify({ message: "Insufficient scope", type: "forbidden" }), { status: 403 });
  };
  const body = await (await route(get("/diag"), env, fetchImpl)).json();
  assert.equal(body.token.ok, true);
  assert.equal(body.token.grantedScope, "content.quran.read");
  assert.equal(body.endpoints.chapters.status, 200);
  assert.equal(body.endpoints.recitations.status, 403);
  assert.match(body.endpoints.recitations.reason, /Insufficient scope/);
  assert.ok(!JSON.stringify(body).includes("secret-xyz"));
});

test("403 errors include Quran Foundation's reason", async () => {
  resetTokenCache();
  const fetchImpl = async (url) => url.endsWith("/oauth2/token")
    ? new Response(JSON.stringify({ access_token: "t", expires_in: 3600 }), { status: 200 })
    : new Response(JSON.stringify({ message: "Forbidden resource" }), { status: 403 });
  const body = await (await route(get("/reciters"), env, fetchImpl)).json();
  assert.match(body.error, /403 .* Forbidden resource/);
});
