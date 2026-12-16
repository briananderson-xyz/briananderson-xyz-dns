terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

resource "cloudflare_dns_record" "verification" {
  for_each = toset(keys(var.verification_records))

  zone_id = var.zone_id
  name    = var.verification_records[each.key].name
  type    = "TXT"
  content = var.verification_records[each.key].value
  proxied = false
  ttl     = try(var.verification_records[each.key].ttl, 3600)
  comment = try(var.verification_records[each.key].comment, "Domain verification record")
}
