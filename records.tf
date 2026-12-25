# DNS record definitions
# Proxied values can be hidden in DNS. Keep private origins in deployment inputs.

locals {
  web_records = {
    "root" = {
      name    = "@"
      type    = "CNAME"
      value   = "c.storage.googleapis.com"
      proxied = true
      ttl     = 1
      comment = "Main domain pointing to Google Storage"
    }
    "www" = {
      name    = "www"
      type    = "CNAME"
      value   = "c.storage.googleapis.com"
      proxied = true
      ttl     = 1
      comment = "WWW subdomain pointing to Google Storage"
    }
    "dev" = {
      name    = "dev"
      type    = "CNAME"
      value   = "c.storage.googleapis.com"
      proxied = true
      ttl     = 1
      comment = "Development environment"
    }
    "admin" = {
      name    = "admin"
      type    = "A"
      value   = "192.0.2.1"
      proxied = true
      ttl     = 1
      comment = "Admin interface"
    }
    "fairview" = {
      name    = "fairview"
      type    = "A"
      value   = "192.0.2.1"
      proxied = true
      ttl     = 1
    }
    "auth" = {
      name    = "auth"
      type    = "CNAME"
      value   = "ghs.googlehosted.com"
      proxied = true
      ttl     = 1
    }
    "domainconnect" = {
      name    = "_domainconnect"
      type    = "CNAME"
      value   = "_domainconnect.domains.squarespace.com"
      proxied = true
      ttl     = 1
    }
  }

  mail_records = {
    mx_servers = [
      { priority = 1, value = "aspmx.l.google.com" },
      { priority = 5, value = "alt1.aspmx.l.google.com" },
      { priority = 5, value = "alt2.aspmx.l.google.com" },
      { priority = 10, value = "alt3.aspmx.l.google.com" },
      { priority = 10, value = "alt4.aspmx.l.google.com" },
    ]
    spf = {
      name  = "@"
      value = "v=spf1 include:_spf.google.com ~all"
    }
    dkim = {
      name  = "google._domainkey"
      value = "v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAoKkd7JKXz50wzbCJMzrKTTB5IN7BbaUd9ydmQ+MeBBRAxLOX1KTZMP41Jc8zzYTztK7F/GTx7J94cmlhBbaYVrAlhk1df8RxvW0A2amnuVFAS0xgmv6qCYAfCG7JHJAaRomBJRmkxwKBL5LbY1ffODrMMz9RMZsD2VI9TD+Lm1dK89mcthPu8LDlf3x3cFCOMw+IRvrwI7FX1cN3qW5qVoEN/h+SH5k82hzfTFyjsraPgIvOtM2Wr9yUuYRor3I/pqkMoThytLP1ABJgbBix3WedabMHF/7munlissz6b6zJcmNajuNIIFqyPidpvwVzcZMmfs+eghXjrq9yVbqTcQIDAQAB"
    }
    dmarc = {
      name  = "_dmarc"
      value = "v=DMARC1; p=none; rua=${join(",", [for address in var.deployment.reporting_addresses : "mailto:${address}"])}"
    }
    # Services that send mail from their own name, so the main domain's mail is untouched.
    senders = {
      "abq-band-directory-dkim" = {
        name    = "resend._domainkey.abqbanddirectory"
        type    = "TXT"
        value   = "p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDV8LkF74yvLZW0RoNH5ZobVlAOIS8VobkGqtPb5zcZ5Jkh/+njh7srnhWjOmeUshBeBQInu0AnkoJTR5Kz2d57hkorDdYOJLW3Ef9ABvDMc+yMLLwPBkhqCXM0/jPVRJ5587jb7kmzCeLnkEMwg6+93v3eP6+kktjPLdLV1Y7akwIDAQAB"
        comment = "ABQ Band Directory mail signature"
      }
      "abq-band-directory-send" = {
        name    = "send.abqbanddirectory"
        type    = "CNAME"
        value   = "send.forge.rmta.net"
        comment = "ABQ Band Directory outgoing mail"
      }
      "abq-band-directory-rsend" = {
        name    = "rsend.abqbanddirectory"
        type    = "CNAME"
        value   = "rsend.forge.rmta.net"
        comment = "ABQ Band Directory outgoing mail"
      }
    }
  }

  verification_records = {
    "api-hosting" = {
      name    = "api"
      value   = var.deployment.hosting_verification
      ttl     = 1
      comment = "Firebase hosting verification for API"
    }
    "api-acme" = {
      name    = "_acme-challenge.api"
      value   = "xd1JQooBpi8m23eTWL_yax6rWZ6MrkQ7k6HfM6P4jgk"
      ttl     = 1
      comment = "ACME challenge for API SSL"
    }
  }

  # The root shows a page listing the cities. Each city's directory has a subdomain.
  bands_domain        = "bands.directory"
  band_directory_host = "abq.${local.bands_domain}"

  # Public websites served through their own tunnels. Anyone can visit these.
  # Private services belong on the shared tunnel, which requires Access.
  public_sites = {
    "abq-band-directory" = {
      hostname    = "abqbanddirectory"
      service_url = "http://app:3000"
      comment     = "ABQ Band Directory"
    }
  }
}
