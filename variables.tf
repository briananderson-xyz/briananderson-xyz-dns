variable "cloudflare_api_token" {
  type        = string
  description = "Cloudflare API Token"
  sensitive   = true
}

variable "cloudflare_zone_id" {
  sensitive   = true
  type        = string
  description = "Cloudflare Zone ID for briananderson.xyz"
}

variable "cloudflare_account_id" {
  sensitive   = true
  type        = string
  description = "Cloudflare Account ID"
}

variable "mcp_gateway_bearer_token" {
  type        = string
  description = "Bearer token for MCP Gateway authentication"
  sensitive   = true
}

variable "origin_verify_token_prod" {
  type        = string
  description = "Shared secret injected by the prod API Worker and required by prod Cloud Run"
  sensitive   = true

  validation {
    condition     = length(trimspace(var.origin_verify_token_prod)) >= 32
    error_message = "origin_verify_token_prod must be at least 32 characters."
  }
}

variable "origin_verify_token_dev" {
  type        = string
  description = "Shared secret injected by the dev API Worker and required by dev Cloud Run"
  sensitive   = true

  validation {
    condition     = length(trimspace(var.origin_verify_token_dev)) >= 32
    error_message = "origin_verify_token_dev must be at least 32 characters."
  }
}

variable "mcp_gateway_routes" {
  sensitive = true
  type = map(object({
    url     = string
    headers = optional(map(string), {})
  }))
  description = "MCP Gateway routes: path prefix → backend"
  default     = {}
}

variable "deployment" {
  description = "Private origins, tunnel routing and Access identities supplied at deployment time."
  sensitive   = true
  type = object({
    origins = object({
      prod = object({ chat_function_url = string, fit_finder_function_url = string })
      dev  = object({ chat_function_url = string, fit_finder_function_url = string })
    })
    reporting_addresses  = list(string)
    hosting_verification = string
    tunnel_name          = string
    services = map(object({
      hostname    = string
      service_url = string
      access = object({
        enabled            = bool
        service_token_name = string
        allowed_emails     = list(string)
        session_duration   = string
      })
    }))
  })

  validation {
    condition = length(distinct(var.deployment.reporting_addresses)) == 2 && alltrue([
      for address in var.deployment.reporting_addresses : can(regex("^[^,; @]+@[^,; @]+$", address))
    ])
    error_message = "Supply two distinct DMARC report mailboxes."
  }

  validation {
    condition = alltrue(flatten([
      for env in values(var.deployment.origins) : [
        for url in values(env) : can(regex("^https://[a-z0-9.-]+\\.run\\.app/?$", url))
      ]
    ]))
    error_message = "Each API origin must be an HTTPS Cloud Run service URL."
  }

  validation {
    condition = length(var.deployment.services) > 0 && alltrue([
      for service in var.deployment.services :
      service.access.enabled && length(service.access.allowed_emails) > 0 &&
      trimspace(service.access.service_token_name) != "" && trimspace(service.hostname) != ""
    ])
    error_message = "Each private service needs a hostname, Access, a named service token and approved email addresses."
  }
}
