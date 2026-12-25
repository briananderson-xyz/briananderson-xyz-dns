variable "account_id" {
  type        = string
  description = "Cloudflare Account ID"
}

variable "zone_id" {
  type        = string
  description = "Cloudflare Zone ID"
}

variable "domain" {
  type        = string
  description = "Domain whose root and www show the page"
}

variable "script_name" {
  type        = string
  description = "Worker name"
}
