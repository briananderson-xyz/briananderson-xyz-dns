import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

// Join the page and the Worker the way Terraform does.
const at = (file) => readFile(new URL(`../modules/placeholder/${file}`, import.meta.url), "utf8");
const html = await at("index.html");
const source = `const page = ${JSON.stringify(html)};\n${await at("worker.js")}`;
const { default: worker } = await import(
  "data:text/javascript;base64," + Buffer.from(source).toString("base64")
);
const get = (url, method = "GET") => worker.fetch(new Request(url, { method }));

test("the root shows the page with browser protections", async () => {
  const response = await get("https://example.com/");
  assert.equal(response.status, 200);
  assert.equal(await response.text(), html);
  assert.match(response.headers.get("content-security-policy"), /default-src 'none'/);
  assert.equal(response.headers.get("x-robots-tag"), "noindex");
});

test("the page loads nothing from anywhere else", () => {
  assert.doesNotMatch(html, /<script|src="http|url\(http|<link[^>]+href="http/);
});

test("www moves to the root and keeps the path", async () => {
  const response = await get("https://www.example.com/a?b=1");
  assert.equal(response.status, 301);
  assert.equal(response.headers.get("location"), "https://example.com/a?b=1");
});

test("unknown addresses are not found, and nothing can be sent", async () => {
  assert.equal((await get("https://example.com/missing")).status, 404);
  assert.equal((await get("https://example.com/", "POST")).status, 405);
  assert.equal(await (await get("https://example.com/", "HEAD")).text(), "");
  assert.equal((await get("https://example.com/favicon.svg")).headers.get("content-type"), "image/svg+xml");
});
