mock_provider "cloudflare" {}
mock_provider "random" {}

variables {
  cloudflare_account_id    = "00000000000000000000000000000000"
  cloudflare_zone_id       = "00000000000000000000000000000000"
  cloudflare_api_token     = "mock"
  mcp_gateway_bearer_token = "mock"
  origin_verify_token_prod = "test-only-production-origin-value"
  origin_verify_token_dev  = "test-only-development-origin-value"
  deployment = {
    origins = {
      prod = { chat_function_url = "https://chat.example.run.app", fit_finder_function_url = "https://fit.example.run.app" }
      dev  = { chat_function_url = "https://dev.example.run.app", fit_finder_function_url = "https://dev-fit.example.run.app" }
    }
    reporting_addresses  = ["reports@example.com", "mail@example.org"]
    hosting_verification = "example-verification-record"
    tunnel_name          = "example"
    services = {
      example = {
        hostname    = "internal"
        service_url = "http://localhost:8080"
        access = {
          enabled            = true
          service_token_name = "example"
          allowed_emails     = ["owner@example.com"]
          session_duration   = "24h"
        }
      }
    }
  }
}

run "safe_records" {
  command = plan

  assert {
    condition = (
      local.mail_records.dmarc.name == "_dmarc" &&
      startswith(local.mail_records.dmarc.value, "v=DMARC1;") &&
      length(regexall("mailto:", local.mail_records.dmarc.value)) == 2 &&
      alltrue([for r in values(local.verification_records) : lower(r.name) != "_dmarc"])
    )
    error_message = "Publish one DMARC policy and retain both reporting destinations."
  }

  assert {
    condition     = alltrue([for r in values(local.mail_records.senders) : contains(["TXT", "CNAME"], r.type) && !contains(["@", "_dmarc", "google._domainkey"], r.name)])
    error_message = "A sending service must never change the main domain's own mail records."
  }

  assert {
    condition     = alltrue([for r in values(local.web_records) : r.name != "home" && !strcontains(r.value, "your-ddns-service")])
    error_message = "A placeholder must never be published."
  }

  assert {
    condition = (
      length(distinct([for s in values(local.public_sites) : s.hostname])) == length(local.public_sites) &&
      length(setintersection(
        toset([for s in values(local.public_sites) : s.hostname]),
        toset(concat([for r in values(local.web_records) : r.name], [for s in values(nonsensitive(var.deployment.services)) : s.hostname], ["mcp"]))
      )) == 0
    )
    error_message = "A public site needs its own hostname, never one used by a private service."
  }
}

run "band_directory_addresses" {
  command = plan

  assert {
    condition     = [for rule in module.public_tunnel["abq-band-directory"].ingress : rule.service] == ["http://app:3000", "http://app:3000", "http_status:404"]
    error_message = "The old and new addresses must reach the same site, with everything else refused."
  }
}
