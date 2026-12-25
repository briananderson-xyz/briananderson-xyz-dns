output "ingress" {
  description = "Hostnames the tunnel answers, in order"
  value       = cloudflare_zero_trust_tunnel_cloudflared_config.site.config.ingress
}
