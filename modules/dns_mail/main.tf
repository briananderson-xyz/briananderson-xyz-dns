terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

resource "cloudflare_dns_record" "mx" {
  for_each = { for idx, mx in var.mail_records.mx_servers : idx => mx }

  zone_id  = var.zone_id
  name     = try(each.value.name, "@")
  type     = "MX"
  content  = each.value.value
  priority = each.value.priority
  proxied  = false
  ttl      = try(each.value.ttl, 3600)
  comment  = "MX record for mail delivery"
}

resource "cloudflare_dns_record" "spf" {
  for_each = var.mail_records.spf != null ? { spf = var.mail_records.spf } : {}

  zone_id = var.zone_id
  name    = each.value.name
  type    = "TXT"
  content = each.value.value
  proxied = false
  ttl     = try(each.value.ttl, 3600)
  comment = "SPF record to prevent spam"
}

resource "cloudflare_dns_record" "dkim" {
  for_each = var.mail_records.dkim != null ? { dkim = var.mail_records.dkim } : {}

  zone_id = var.zone_id
  name    = each.value.name
  type    = "TXT"
  content = each.value.value
  proxied = false
  ttl     = try(each.value.ttl, 3600)
  comment = "DKIM record for email authentication"
}

resource "cloudflare_dns_record" "dmarc" {
  for_each = toset(nonsensitive(var.mail_records.dmarc != null) ? ["dmarc"] : [])

  zone_id = var.zone_id
  name    = var.mail_records.dmarc.name
  type    = "TXT"
  content = var.mail_records.dmarc.value
  proxied = false
  ttl     = try(var.mail_records.dmarc.ttl, 3600)
  comment = "DMARC record for email policy"
}

resource "cloudflare_dns_record" "sender" {
  for_each = nonsensitive(toset(keys(var.mail_records.senders)))

  zone_id = var.zone_id
  name    = var.mail_records.senders[each.key].name
  type    = var.mail_records.senders[each.key].type
  content = var.mail_records.senders[each.key].value
  proxied = false
  ttl     = 1
  comment = var.mail_records.senders[each.key].comment
}
