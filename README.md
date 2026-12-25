# DNS and edge services for briananderson.xyz and bands.directory

Terraform manages Cloudflare DNS, mail authentication, HTTPS redirects, two API Workers and a private service gateway. The public configuration shows how the pieces fit together. Origins, private routes, allowed identities and deployment credentials come from private inputs.

## Validate locally

Use Terraform 1.15.8, Node.js 24 and Python 3. These checks use mocked Cloudflare resources and do not require credentials.

```sh
terraform fmt -check -recursive
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
node --test tests/*.test.mjs
python3 -m unittest discover -s tests
```

## Deploy

Open a pull request against `main`. The required DNS validation check compares
the proposed merge with its base using Terraform's mock providers and example
inputs. Same-repository PRs receive one updated plan comment with action counts.
Fork and Dependabot previews appear in the validation summary. No PR code
receives cloud credentials. Review the source diff alongside the preview.

Merging triggers a fresh, locked plan against production. If the live resource
addresses and actions match the preview, the workflow applies that exact plan
automatically. A difference or a newer main revision stops the deployment.
The [recovery procedure](docs/secrets-setup.md#deployment-review) covers live
drift and changes to private resources that example inputs cannot predict.

## Reference

- [Architecture and state](docs/architecture.md)
- [Records and mail policy](docs/dns-records.md)
- [Deployment credentials and Google Cloud access](docs/secrets-setup.md)
- [API spending controls and rate limits](docs/api-kill-switch.md)
