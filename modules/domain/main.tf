terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

# A domain registered elsewhere and served by Cloudflare. It goes live once the
# registrar uses the name servers this module returns.
resource "cloudflare_zone" "domain" {
  account = { id = var.account_id }
  name    = var.name
  type    = "full"

  # Removing a zone removes every record in it.
  lifecycle {
    prevent_destroy = true
  }
}

resource "cloudflare_zone_setting" "always_use_https" {
  zone_id    = cloudflare_zone.domain.id
  setting_id = "always_use_https"
  value      = "on"
}

# Nothing sends mail as the bare domain, so receivers should refuse anyone who
# tries. A service that sends mail signs as its own subdomain.
resource "cloudflare_dns_record" "no_mail" {
  for_each = {
    "@"      = "v=spf1 -all"
    "_dmarc" = "v=DMARC1; p=reject"
  }

  zone_id = cloudflare_zone.domain.id
  name    = each.key == "@" ? var.name : "${each.key}.${var.name}"
  type    = "TXT"
  content = "\"${each.value}\""
  proxied = false
  ttl     = 1
  comment = "This domain sends no mail"
}
