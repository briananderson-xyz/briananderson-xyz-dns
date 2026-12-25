terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

# One self-contained page at the root of a domain. It needs no server.
resource "cloudflare_workers_script" "page" {
  account_id  = var.account_id
  script_name = var.script_name
  content     = "const page = ${jsonencode(file("${path.module}/index.html"))};\n${file("${path.module}/worker.js")}"
  main_module = "worker.js"
}

# The Worker answers before a request could reach this reserved address.
resource "cloudflare_dns_record" "page" {
  for_each = local.hostnames

  zone_id = var.zone_id
  name    = each.value
  type    = "A"
  content = "192.0.2.1"
  proxied = true
  ttl     = 1
  comment = "Placeholder page"
}

resource "cloudflare_workers_route" "page" {
  for_each = local.hostnames

  zone_id = var.zone_id
  pattern = "${each.value}/*"
  script  = cloudflare_workers_script.page.script_name
}

locals {
  hostnames = { root = var.domain, www = "www.${var.domain}" }
}
