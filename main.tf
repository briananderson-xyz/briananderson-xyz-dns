module "dns_web" {
  source = "./modules/dns_web"

  zone_id     = var.cloudflare_zone_id
  web_records = local.web_records
}

module "dns_mail" {
  source = "./modules/dns_mail"

  zone_id      = var.cloudflare_zone_id
  mail_records = local.mail_records
}

module "dns_homelab" {
  source = "./modules/dns_homelab"

  zone_id  = var.cloudflare_zone_id
  services = {}
}

module "dns_verification" {
  source = "./modules/dns_verification"

  zone_id              = var.cloudflare_zone_id
  verification_records = local.verification_records
}

module "api_worker" {
  source = "./modules/api_worker"

  account_id              = var.cloudflare_account_id
  zone_id                 = var.cloudflare_zone_id
  chat_function_url       = var.deployment.origins.prod.chat_function_url
  fit_finder_function_url = var.deployment.origins.prod.fit_finder_function_url
  burst_namespace_id      = "71201"
  origin_verify_token     = var.origin_verify_token_prod
}

module "api_worker_dev" {
  source = "./modules/api_worker"

  account_id              = var.cloudflare_account_id
  zone_id                 = var.cloudflare_zone_id
  chat_function_url       = var.deployment.origins.dev.chat_function_url
  fit_finder_function_url = var.deployment.origins.dev.fit_finder_function_url
  burst_namespace_id      = "71202"
  origin_verify_token     = var.origin_verify_token_dev
  script_name             = "api-proxy-dev"
  route_pattern           = "api-dev.briananderson.xyz/*"
  dns_name                = "api-dev.briananderson.xyz"
}

module "zone_settings" {
  source = "./modules/zone_settings"

  zone_id          = var.cloudflare_zone_id
  domain           = "briananderson.xyz"
  always_use_https = true
  www_redirect     = true
}

module "dns_tunnel" {
  source = "./modules/dns_tunnel"

  account_id  = var.cloudflare_account_id
  zone_id     = var.cloudflare_zone_id
  domain      = "briananderson.xyz"
  tunnel_name = var.deployment.tunnel_name
  services    = var.deployment.services
}

module "public_tunnel" {
  source   = "./modules/public_tunnel"
  for_each = local.public_sites

  account_id  = var.cloudflare_account_id
  zone_id     = var.cloudflare_zone_id
  domain      = "briananderson.xyz"
  name        = each.key
  hostname    = each.value.hostname
  service_url = each.value.service_url
  comment     = each.value.comment
}

module "mcp_gateway" {
  source = "./modules/mcp_gateway"

  account_id   = var.cloudflare_account_id
  zone_id      = var.cloudflare_zone_id
  hostname     = "mcp"
  domain       = "briananderson.xyz"
  bearer_token = var.mcp_gateway_bearer_token
  routes       = var.mcp_gateway_routes
}

# bands.directory has a repository of its own now. Forget the domain here without touching it.
removed {
  from = module.bands_directory.cloudflare_zone.domain

  lifecycle {
    destroy = false
  }
}
