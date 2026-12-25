# Architecture

The root configuration wires public DNS records from `records.tf` and private deployment values into these modules.

| Module | Responsibility |
| --- | --- |
| dns_web | Web records |
| dns_mail | Mail routing and authentication |
| dns_verification | Public domain ownership checks |
| dns_homelab | Optional direct host records, empty by default |
| zone_settings | HTTPS enforcement, redirects and static website security headers |
| api_worker | Separate dev and production API routes, limits and KV namespaces |
| dns_tunnel | Shared tunnel with an explicit catch-all 404 and service-specific Access policies |
| public_tunnel | One tunnel per website, with no Access policy. A site can answer at addresses in other domains too |
| domain | A domain registered elsewhere: its zone, HTTPS enforcement and records that say it sends no mail |
| placeholder | One self-contained page for a domain's root and www, served by a Worker |
| mcp_gateway | Bearer-authenticated gateway with private routing and an allowlist of forwarded headers |

The website’s public MCP endpoint runs through the API Worker. The separate gateway serves configured private services. The gateway receives an empty route map by default. A change to that map needs a private input, especially when it contains authentication headers.

## Static website headers

The zone response header transform targets the root, www and dev website hosts. The rule sets the same five headers on documents, downloads and error responses. The API and private services retain their own policies.

The website repository generates the [reference policy](https://github.com/briananderson-xyz/briananderson-xyz/blob/main/site/security/cloudflare-activation-policy.json). When it changes, copy the response header values into [site-headers.json](../modules/zone_settings/site-headers.json) with lowercase names and review the diff. Keep the entire response transform phase in Terraform. For a proposed creation, the main workflow checks that Cloudflare returns 404 for the phase. Only fixed diagnostic categories can reach public logs. If a phase already exists outside state, reconcile its rules and import it before applying.

From the website’s `site/` directory, check both sites after deployment.

```sh
node scripts/check-live-headers.mjs https://dev.briananderson.xyz
node scripts/check-live-headers.mjs https://briananderson.xyz
```

Check the status and header values separately when dev has pages awaiting publication. Verify that the Cloudflare Web Analytics beacon loads and sends measurements to the same origin. HSTS covers subdomains for one year, so every new browser-facing hostname needs working HTTPS.

## State and deployment

GCS stores Terraform state under the existing DNS prefix. The backend uses native locking. A deployment waits for the lock and running deployments finish before the next one starts. Investigate the lock owner before manual recovery.

State files, plans and provider diagnostics can contain secrets, including values marked sensitive. Keep them private. The workflow uses a temporary directory for the plan and discards it on exit. For DNS updates, the summary lists changed fields from a fixed set of names. Public summaries omit resource instance keys, identifiers, values and provider output. When the resource values are identical and the sensitivity markers change, the summary groups those updates separately. PR validation seeds temporary state from the base configuration using mock
providers. A second plan against that base identifies mock provider noise.
Only changes identical to that baseline are excluded from the proposed plan.
The main workflow repeats this comparison after merge and checks the live
plan against a fingerprint of the expected resource addresses and actions.
Values can differ between example and private inputs. Manual recovery uses
a separate digest that includes values and the main commit.

The main workflow uses Google Workload Identity Federation for state access. Cloudflare still requires API credentials. See [credential setup](secrets-setup.md) for provisioning and access limits.
