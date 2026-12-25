// Terraform puts the page in front of this file as `const page`.
const icon =
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><rect width="32" height="32" rx="7" fill="#125350"/><path fill="#ffbc42" d="M6 16h5v10H6zM13.5 6h5v20h-5zM21 12h5v14h-5z"/></svg>';
const headers = {
  "content-security-policy":
    "default-src 'none'; style-src 'unsafe-inline'; font-src data:; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  "referrer-policy": "strict-origin-when-cross-origin",
  "strict-transport-security": "max-age=31536000",
  "x-content-type-options": "nosniff",
  // Remove once the directory itself is open to search engines.
  "x-robots-tag": "noindex",
  "cache-control": "public, max-age=300",
};

export default {
  async fetch(request) {
    const url = new URL(request.url);
    if (!["GET", "HEAD"].includes(request.method))
      return new Response(null, { status: 405, headers: { allow: "GET, HEAD" } });
    if (url.hostname.startsWith("www.")) {
      url.hostname = url.hostname.slice(4);
      return Response.redirect(url.href, 301);
    }
    const file = {
      "/": [page, "text/html; charset=utf-8"],
      "/favicon.svg": [icon, "image/svg+xml"],
    }[url.pathname];
    const [body, type] = file ?? [page, "text/html; charset=utf-8"];
    return new Response(request.method === "HEAD" ? null : body, {
      status: file ? 200 : 404,
      headers: { ...headers, "content-type": type },
    });
  },
};
