output "zone_id" {
  description = "Cloudflare Zone ID"
  value       = cloudflare_zone.domain.id
}

output "name_servers" {
  description = "Name servers to enter at the registrar"
  value       = cloudflare_zone.domain.name_servers
}
