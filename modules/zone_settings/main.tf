terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

resource "cloudflare_zone_setting" "always_use_https" {
  count = var.always_use_https ? 1 : 0

  zone_id    = var.zone_id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_ruleset" "www_redirect" {
  count = var.www_redirect ? 1 : 0

  zone_id     = var.zone_id
  name        = "www-to-root-redirect"
  description = "Redirect www to root domain"
  kind        = "zone"
  phase       = "http_request_dynamic_redirect"

  rules = [{
    ref         = "redirect_www_to_root"
    description = "301 redirect www.${var.domain} to ${var.domain}"
    expression  = "(starts_with(http.host, \"www.\"))"
    action      = "redirect"
    enabled     = true
    action_parameters = {
      from_value = {
        status_code = 301
        target_url = {
          expression = "concat(\"https://${var.domain}\", http.request.uri.path)"
        }
        preserve_query_string = true
      }
    }
  }]
}

# The static origin cannot set these headers. Scope the transform to the site,
# leaving API Workers, Access applications and other hostnames alone.
resource "cloudflare_ruleset" "site_headers" {
  zone_id = var.zone_id
  name    = "Website response headers"
  kind    = "zone"
  phase   = "http_response_headers_transform"

  rules = [{
    ref         = "website_security_headers"
    description = "Set browser security headers for the static website"
    expression  = "(http.host in {\"${var.domain}\" \"www.${var.domain}\" \"dev.${var.domain}\"})"
    action      = "rewrite"
    enabled     = true
    action_parameters = {
      headers = {
        for name, value in jsondecode(file("${path.module}/site-headers.json")) :
        name => { operation = "set", value = value }
      }
    }
  }]
}
