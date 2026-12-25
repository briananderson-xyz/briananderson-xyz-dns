# Deployment inputs

Keep private files outside the repository. Start from the [example inputs](../terraform.tfvars.example) and replace every placeholder before planning with live credentials.

| GitHub secret | Purpose |
| --- | --- |
| DNS_STATE_BUCKET | Existing GCS state bucket name |
| DNS_DEPLOYMENT | JSON object matching the deployment variable in variables.tf |
| DNS_WIF_PROVIDER | Dedicated Workload Identity Federation provider |
| DNS_WIF_SA_EMAIL | Dedicated service account for the DNS state prefix |
| CLOUDFLARE_API_TOKEN | Restricted Cloudflare deployment token |
| CLOUDFLARE_ZONE_ID, CLOUDFLARE_ACCOUNT_ID | Deployment scope |
| MCP_GATEWAY_TOKEN | Gateway authentication |
| ORIGIN_VERIFY_TOKEN_PROD, ORIGIN_VERIFY_TOKEN_DEV | Distinct shared secrets for the corresponding Cloud Run services |

Cloudflare access must cover every managed DNS zone. Adding a domain also needs Zone Edit on all zones in the account. The token covers zone settings, redirects, Worker routes, scripts, KV, tunnels, Access applications, policies and service tokens. Cloudflare lists Zone Transform Rules Write and Account Rulesets Read for [response header transforms](https://developers.cloudflare.com/terraform/additional-configurations/transform-rules/#create-a-response-header-transform-rule). Limit the token to the intended account and zone. If a token is exposed, revoke it at the issuer and replace it everywhere it was used. Changing a GitHub secret alone leaves the old credential valid.

The deployment input also contains the two DMARC report destinations and the hosting verification record. These TXT values are visible through public DNS.

Keep service map keys stable when updating the private deployment input. Terraform uses those keys to identify existing resources. Each service has a separate Access token. Verify clients use their corresponding credentials before changing a policy.

## State access

Set `PROJECT_ID`, `DNS_STATE_BUCKET` and `GITHUB_REPOSITORY` in an authenticated admin shell. Verify uniform bucket-level access is enabled for conditional IAM grants. Run `./setup_oidc.sh` to create a dedicated pool and service account. The script also writes the three DNS state secrets to GitHub. It requires the Google Cloud and GitHub CLIs.

The provider accepts the repository and owner IDs, main ref, Terraform workflow path and permitted events. Object administration is restricted to the DNS state prefix. Workspace discovery requires listing object names at bucket scope. The script leaves existing shared identities intact. The workflow requires the dedicated DNS credentials. Retire obsolete grants only after checking their other consumers.

## Deployment review

Review the PR diff and the action counts together. The preview uses example
services and cannot detect live drift or changes to secret inputs. On merge
the workflow recomputes the comparison on the exact before and after commits.
Only the main job authenticates to Google Cloud, locks state and plans with
production inputs. A matching set of resource addresses and actions allows
automatic apply. The workflow checks main again before applying the saved file.

If the live actions differ, investigate the private configuration and the
main job summary. Prefer reconciling the source through another PR. For
intentional differences, run **Terraform** manually on main with a blank
digest, review the live summary, then run it again with that plan digest on
the same revision. A changed digest or main commit stops recovery.

For private troubleshooting, use `terraform init -reconfigure -backend-config="bucket=$DNS_STATE_BUCKET" -lockfile=readonly`
and `terraform plan -input=false -lock-timeout=5m -var-file="$PRIVATE_INPUTS"`.
Keep plan files and provider logs private.
