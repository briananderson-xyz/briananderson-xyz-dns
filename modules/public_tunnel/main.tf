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
    ingress = [
      {
        hostname = "${var.hostname}.${var.domain}"
        service  = var.service_url
      },
      {
        # Catch-all rule (required by Cloudflare)
        service = "http_status:404"
      },
    ]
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
