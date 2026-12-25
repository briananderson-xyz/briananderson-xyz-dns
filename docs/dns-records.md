# DNS records

The web records and mail policies are in [records.tf](../records.tf). The API modules create their own proxied records and Worker routes. A proxied record can hide its target from public DNS, so keep private origin targets in deployment inputs.

## Mail

Google Workspace receives mail through the MX records. SPF lists authorized senders. The DKIM TXT record contains the public verification key.

Publish exactly one DMARC TXT policy at the policy hostname. Both aggregate report addresses belong in its comma-separated reporting list. The policy stays in monitoring mode while reports are reviewed. Verify legitimate senders pass alignment before moving to quarantine or reject.

A service that sends its own mail uses a name of its own, listed under `senders`. Its records never change the main domain's SPF or MX.

## Changes

Check ownership of every target before adding a record. Remove obsolete aliases and avoid example hostnames in deployed records. TTL 1 selects automatic TTL in Cloudflare. Verify NS delegation and mail records against the authoritative nameservers after deployment.

## Adding a domain

The `domain` module creates the zone. After the first deployment the workflow summary lists its two name servers. Enter them at the registrar in place of the registrar's own. Cloudflare checks for the change and then issues the certificate, so the addresses answer over HTTPS only after that.

`bands.directory` shows one page listing the cities. Each city's directory has its own subdomain, starting with `abq`.
