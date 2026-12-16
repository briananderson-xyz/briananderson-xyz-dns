// Both API environments use this Worker, with separate rate limits and KV.
export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    const ALLOWED_ORIGINS = [
      "https://briananderson.xyz",
      "https://www.briananderson.xyz",
      "https://dev.briananderson.xyz",
    ];

    const origin = request.headers.get("Origin");
    const allowOrigin = ALLOWED_ORIGINS.includes(origin)
      ? origin
      : ALLOWED_ORIGINS[0];

    const corsHeaders = {
      "Access-Control-Allow-Origin": allowOrigin,
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type",
      "Access-Control-Max-Age": "86400",
      Vary: "Origin",
    };

    // CORS preflight
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    // /chat and /fit-finder forward to a Cloud Run service root. The MCP server
    // lives on the chat service at the /mcp path (CHAT_URL is a base URL).
    const chatBase = env.CHAT_URL?.replace(/\/$/, "");
    const routes = {
      "/chat": env.CHAT_URL,
      "/fit-finder": env.FIT_FINDER_URL,
      "/mcp": chatBase && chatBase + "/mcp",
    };

    if (!Object.hasOwn(routes, url.pathname)) {
      return jsonError("Not found", 404, corsHeaders);
    }

    const target = routes[url.pathname];
    const allowed = url.pathname === "/mcp" ? ["GET", "POST"] : ["POST"];
    if (!allowed.includes(request.method)) {
      return jsonError("Method not allowed", 405, {
        ...corsHeaders,
        Allow: allowed.join(", "),
      });
    }

    const unavailable = () =>
      jsonError(
        "AI features are temporarily unavailable. Please try again later.",
        503,
        corsHeaders,
        "ai_disabled",
      );
    const limited = (seconds) =>
      jsonError(
        "Rate limit exceeded. Please slow down and try again shortly.",
        429,
        corsHeaders,
        "rate_limited",
        seconds,
      );
    const ip = request.headers.get("cf-connecting-ip");
    if (
      !ip ||
      !target ||
      !env.ORIGIN_VERIFY_TOKEN ||
      !env.API_STATE ||
      !env.BURST_LIMIT
    ) {
      return unavailable();
    }

    try {
      // Native per-location burst limiting keeps concurrent requests from
      // relying on a non-atomic KV read, increment and write.
      const verdict = await env.BURST_LIMIT.limit({ key: ip });
      if (!verdict.success) return limited(60);
      const enabled = await env.API_STATE.get("ai_enabled");
      if (enabled !== null && enabled !== "true") return unavailable();

      const limit = Number(env.RATE_LIMIT || "15");
      const windowSeconds = Number(env.RATE_WINDOW_SECONDS || "600");
      const now = Math.floor(Date.now() / 1000);
      const bucket = Math.floor(now / windowSeconds);
      const rateKey = "rl:" + ip + ":" + bucket;
      const current = Number((await env.API_STATE.get(rateKey)) ?? "0");
      if (!Number.isSafeInteger(current) || current < 0) return unavailable();
      if (current >= limit)
        return limited(windowSeconds - (now % windowSeconds));
      try {
        await env.API_STATE.put(rateKey, String(current + 1), {
          expirationTtl: windowSeconds,
        });
      } catch (error) {
        // KV rate-limits writes to one key. Keep the native burst guard
        // active when two legitimate requests arrive in the same second.
        if (!/429|too many requests/i.test(String(error))) throw error;
      }
    } catch {
      return unavailable();
    }

    // Forward Content-Type, plus Accept for the MCP Streamable HTTP transport,
    // which requires the client's Accept header to reach the origin. Harmless
    // for /chat and /fit-finder.
    const forwardHeaders = {
      "Content-Type": request.headers.get("Content-Type") || "application/json",
      "X-Origin-Verify": env.ORIGIN_VERIFY_TOKEN,
    };
    const accept = request.headers.get("Accept");
    if (accept) forwardHeaders["Accept"] = accept;

    // Forward request to the Cloud Run target
    const response = await fetch(target, {
      method: request.method,
      redirect: "manual",
      headers: forwardHeaders,
      body: request.method !== "GET" ? request.body : undefined,
    });

    // Return response with CORS headers
    const newResponse = new Response(response.body, response);
    newResponse.headers.set("Access-Control-Allow-Origin", allowOrigin);
    if (
      !newResponse.headers
        .get("Vary")
        ?.split(/,\s*/)
        .some((v) => v.toLowerCase() === "origin")
    ) {
      newResponse.headers.append("Vary", "Origin");
    }
    newResponse.headers.set("Cache-Control", "no-store");
    return newResponse;
  },
};

function jsonError(message, status, corsHeaders, code, retryAfterSeconds) {
  const headers = { "Content-Type": "application/json", ...corsHeaders };
  if (retryAfterSeconds) headers["Retry-After"] = String(retryAfterSeconds);
  const body = { error: message };
  if (code) body.code = code;
  return new Response(JSON.stringify(body), { status, headers });
}
