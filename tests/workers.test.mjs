import test from "node:test";
import assert from "node:assert/strict";
import api from "../modules/api_worker/worker.js";
import gateway from "../modules/mcp_gateway/worker.js";

const origin = "https://dev.briananderson.xyz";
const request = (path, method = "POST") =>
  new Request("https://edge.example" + path, {
    method,
    headers: {
      Origin: origin,
      "CF-Connecting-IP": "192.0.2.1",
      "Content-Type": "application/json",
      Accept: "application/json, text/event-stream",
      Authorization: "Bearer example",
      "X-Origin-Verify": "untrusted",
      Cookie: "session=example",
      "CF-Access-Client-Secret": "untrusted",
    },
  });

function setup(t) {
  const fetch = t.mock.method(
    globalThis,
    "fetch",
    async () => new Response("ok"),
  );
  const data = new Map();
  const env = {
    API_STATE: {
      get: async (key) => data.get(key) ?? null,
      put: async (key, value) => data.set(key, value),
    },
    BURST_LIMIT: { limit: async () => ({ success: true }) },
    CHAT_URL: "https://chat.example/",
    FIT_FINDER_URL: "https://fit.example/",
    ORIGIN_VERIFY_TOKEN: "fixture",
  };
  return { fetch, data, env };
}

test("preflight, bad paths and invalid methods never reach an origin", async (t) => {
  const { fetch } = setup(t);
  for (const [path, method, status] of [
    ["/chat", "OPTIONS", 204],
    ["/unknown", "POST", 404],
    ["/chat", "GET", 405],
    ["/fit-finder", "DELETE", 405],
  ])
    assert.equal((await api.fetch(request(path, method), {})).status, status);
  assert.equal(fetch.mock.callCount(), 0);
});

test("chat, Fit Finder and MCP use the expected upstream and private header", async (t) => {
  const { fetch, env } = setup(t);
  for (const [path, target] of [
    ["/chat", env.CHAT_URL],
    ["/fit-finder", env.FIT_FINDER_URL],
    ["/mcp", env.CHAT_URL + "mcp"],
  ]) {
    const res = await api.fetch(request(path), env);
    const [url, init] = fetch.mock.calls.at(-1).arguments;
    assert.equal(url, target);
    assert.equal(init.redirect, "manual");
    assert.equal(init.headers["X-Origin-Verify"], "fixture");
    assert.equal(init.headers["Authorization"], undefined);
    assert.equal(init.headers.Accept, "application/json, text/event-stream");
    assert.equal(res.headers.get("Access-Control-Allow-Origin"), origin);
    assert.equal(res.headers.get("Vary"), "Origin");
    assert.equal(res.headers.get("Cache-Control"), "no-store");
  }
});

test("missing protection, invalid switch values and outages stop billable requests", async (t) => {
  const { fetch, data, env } = setup(t);
  for (const key of ["API_STATE", "BURST_LIMIT", "ORIGIN_VERIFY_TOKEN"]) {
    assert.equal(
      (await api.fetch(request("/chat"), { ...env, [key]: undefined })).status,
      503,
    );
  }
  for (const v of ["false", "invalid"]) {
    data.set("ai_enabled", v);
    assert.equal(
      (await (await api.fetch(request("/chat"), env)).json()).code,
      "ai_disabled",
    );
  }
  env.API_STATE.get = async () => {
    throw new Error("unavailable");
  };
  assert.equal((await api.fetch(request("/mcp"), env)).status, 503);
  assert.equal(fetch.mock.callCount(), 0);
});

test("native burst and shared long-window limits both return 429", async (t) => {
  const { fetch, env } = setup(t);
  env.RATE_LIMIT = "1";
  assert.equal((await api.fetch(request("/chat"), env)).status, 200);
  const over = await api.fetch(request("/fit-finder"), env);
  assert.equal(over.status, 429);
  assert.ok(Number(over.headers.get("Retry-After")) > 0);
  env.BURST_LIMIT.limit = async () => ({ success: false });
  const burst = await api.fetch(request("/mcp"), env);
  assert.equal(burst.status, 429);
  assert.equal(burst.headers.get("Retry-After"), "60");
  assert.equal(fetch.mock.callCount(), 1);
});

test("gateway passes only protocol headers and configured credentials", async (t) => {
  const { fetch } = setup(t);
  const env = {
    BEARER_TOKEN: "example",
    ROUTES: JSON.stringify({
      service: {
        url: "https://backend.example",
        headers: { "CF-Access-Client-Secret": "configured" },
      },
    }),
  };
  assert.equal((await gateway.fetch(request("/service/"), {})).status, 403);
  assert.equal((await gateway.fetch(request("/missing/"), env)).status, 404);
  await gateway.fetch(request("/service/mcp", "GET"), env);
  const [upstream] = fetch.mock.calls[0].arguments;
  assert.equal(upstream.redirect, "manual");
  assert.equal(upstream.headers.get("CF-Access-Client-Secret"), "configured");
  for (const h of ["Cookie", "Authorization", "X-Origin-Verify"])
    assert.equal(upstream.headers.get(h), null);
});
