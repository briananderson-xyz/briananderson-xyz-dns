mock_provider "cloudflare" {}

run "static_site_headers" {
  command = plan

  module {
    source = "./modules/zone_settings"
  }

  variables {
    zone_id = "00000000000000000000000000000000"
    domain  = "example.org"
  }

  assert {
    condition = (
      cloudflare_ruleset.site_headers.kind == "zone" &&
      cloudflare_ruleset.site_headers.phase == "http_response_headers_transform" &&
      length(cloudflare_ruleset.site_headers.rules) == 1 &&
      cloudflare_ruleset.site_headers.rules[0].enabled &&
      cloudflare_ruleset.site_headers.rules[0].action == "rewrite" &&
      cloudflare_ruleset.site_headers.rules[0].expression == "(http.host in {\"example.org\" \"www.example.org\" \"dev.example.org\"})"
    )
    error_message = "Only the root, www and dev website hosts should receive the website policy."
  }

  assert {
    condition = (
      length(cloudflare_ruleset.site_headers.rules[0].action_parameters.headers) == 5 &&
      alltrue([for h in values(cloudflare_ruleset.site_headers.rules[0].action_parameters.headers) : h.operation == "set"]) &&
      alltrue([for name, value in {
        "strict-transport-security" = "max-age=31536000; includeSubDomains"
        "x-content-type-options"    = "nosniff"
        "referrer-policy"           = "strict-origin-when-cross-origin"
        "permissions-policy"        = "camera=(), microphone=(), geolocation=(), payment=(), usb=()"
      } : cloudflare_ruleset.site_headers.rules[0].action_parameters.headers[name].value == value]) &&
      alltrue([for directive in ["default-src 'self'", "object-src 'none'", "frame-ancestors 'none'"] :
        contains(split("; ", cloudflare_ruleset.site_headers.rules[0].action_parameters.headers["content-security-policy"].value), directive)
      ])
    )
    error_message = "Set all five browser security headers and deny framing and plugins."
  }

  assert {
    condition = anytrue([
      for directive in split("; ", cloudflare_ruleset.site_headers.rules[0].action_parameters.headers["content-security-policy"].value) :
      startswith(directive, "script-src ") &&
      contains(split(" ", directive), "https://static.cloudflareinsights.com/beacon.min.js") &&
      contains(split(" ", directive), "https://static.cloudflareinsights.com/beacon.min.js/")
    ])
    error_message = "Allow the Cloudflare beacon and its versioned paths in script-src."
  }
}
