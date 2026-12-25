variable "zone_id" {
  type        = string
  description = "Cloudflare Zone ID"
}

variable "account_id" {
  type        = string
  description = "Cloudflare Account ID"
}

variable "domain" {
  type        = string
  description = "Base domain"
}

variable "name" {
  type        = string
  description = "Tunnel name"
}

variable "hostname" {
  type        = string
  description = "Public subdomain"

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.hostname))
    error_message = "Use a single lowercase subdomain label."
  }
}

variable "service_url" {
  type        = string
  description = "Address of the site as seen by its own connector"
}

variable "comment" {
  type        = string
  description = "What the record is for"
}

variable "other_addresses" {
  type        = map(string)
  description = "Full hostnames in other domains that show the same site, each with its zone ID"
  default     = {}
}
