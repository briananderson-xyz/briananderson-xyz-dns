terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

# Each public site has its own tunnel. A connector for one site can never
# receive traffic for another, or for the private services on the shared tunnel.
resource "cloudflare_zero_trust_tunnel_cloudflared" "site" {
  account_id = var.account_id
  name       = var.name
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "site" {
  account_id = var.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.site.id

  config = {
    ingress = concat(
      [for name in concat(["${var.hostname}.${var.domain}"], sort(keys(var.other_addresses))) : {
        hostname = name
        service  = var.service_url
      }],
      # Catch-all rule (required by Cloudflare)
      [{ hostname = null, service = "http_status:404" }],
    )
  }
}

resource "cloudflare_dns_record" "site" {
  zone_id = var.zone_id
  name    = "${var.hostname}.${var.domain}"
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.site.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
  comment = var.comment

  # Publish the name only once the tunnel knows where to send it.
  depends_on = [cloudflare_zero_trust_tunnel_cloudflared_config.site]
}

# The same site at addresses in other domains.
resource "cloudflare_dns_record" "other" {
  for_each = var.other_addresses

  zone_id = each.value
  name    = each.key
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.site.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
  comment = var.comment

  depends_on = [cloudflare_zero_trust_tunnel_cloudflared_config.site]
}
