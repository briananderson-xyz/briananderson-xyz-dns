terraform {
  backend "gcs" {
    prefix = "dns/prod"
  }
}
