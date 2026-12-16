# API spending controls

Production and dev each use a separate Worker, Cloudflare rate limit namespace and KV namespace. Chat, Fit Finder and the public MCP route share the limits for each environment.

The native limit allows 15 requests per minute per client IP at a Cloudflare location. KV adds a shared 15-request window over ten minutes. Concurrent writes and KV propagation make the longer window approximate. A write throttle can skip a count while the native limiter remains active. Neither limit guarantees a dollar ceiling. Set spending controls with the model provider as well.

## Disable an environment

Get the intended namespace ID privately with `terraform output -raw api_state_kv_namespace_id` or `terraform output -raw api_state_kv_namespace_id_dev`. Set the remote key with Wrangler.

```sh
wrangler kv key put ai_enabled false --namespace-id "$NAMESPACE_ID" --remote
```

After verifying billing and API health, remove the key to resume service.

```sh
wrangler kv key delete ai_enabled --namespace-id "$NAMESPACE_ID" --remote
```

Allow time for KV propagation. The key may be absent or equal to `true` during normal operation. An explicit disable, an unexpected value, a missing binding or a failed protection read prevents forwarding and returns HTTP 503. Limits return HTTP 429 with a retry interval. Preflight requests do not contact the origin.
