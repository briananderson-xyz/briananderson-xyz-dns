# DNS and edge services for briananderson.xyz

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

Pull requests run local checks without a cloud identity. After a merge, the main workflow produces a locked Terraform plan. The public job summary contains resource types, action counts and a digest. Review any removals, replacements or unexpected updates before applying.

Run **Terraform** on the same main revision with the reviewed digest to deploy. The job creates a fresh locked plan, compares its digest, checks the main revision again and applies that exact file. An empty digest produces a plan only. A changed plan or revision requires another review.

## Reference

- [Architecture and state](docs/architecture.md)
- [Records and mail policy](docs/dns-records.md)
- [Deployment credentials and Google Cloud access](docs/secrets-setup.md)
- [API spending controls and rate limits](docs/api-kill-switch.md)
