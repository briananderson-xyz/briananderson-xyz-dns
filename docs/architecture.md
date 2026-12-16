# Architecture

The root configuration wires public DNS records from `records.tf` and private deployment values into these modules.

| Module | Responsibility |
| --- | --- |
| dns_web | Web records |
| dns_mail | Mail routing and authentication |
| dns_verification | Public domain ownership checks |
| dns_homelab | Optional direct host records, empty by default |
| zone_settings | HTTPS enforcement and redirect rules |
| api_worker | Separate dev and production API routes, limits and KV namespaces |
| dns_tunnel | Shared tunnel with an explicit catch-all 404 and service-specific Access policies |
| mcp_gateway | Bearer-authenticated gateway with private routing and an allowlist of forwarded headers |

The website’s public MCP endpoint runs through the API Worker. The separate gateway serves configured private services. The gateway receives an empty route map by default. A change to that map needs a private input, especially when it contains authentication headers.

## State and deployment

GCS stores Terraform state under the existing DNS prefix. The backend uses native locking. A deployment waits for the lock and running deployments finish before the next one starts. Investigate the lock owner before manual recovery.

State files, plans and provider diagnostics can contain secrets, including values marked sensitive. Keep them private. The workflow uses a temporary directory for the plan and discards it on exit. For DNS updates, the summary lists changed fields from a fixed set of names. Public summaries omit resource instance keys, identifiers, values and provider output. When the resource values are identical and the sensitivity markers change, the summary groups those updates separately. A digest binds the intended resource changes to the main commit.

The main workflow uses Google Workload Identity Federation for state access. Cloudflare still requires API credentials. See [credential setup](secrets-setup.md) for provisioning and access limits.
