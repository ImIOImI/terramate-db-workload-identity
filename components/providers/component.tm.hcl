define "component" "metadata" {
  class       = "components/providers"
  version     = "0.2.0"
  name        = "providers"
  description = "terraform block (pins + S3 backend), aws provider and optional kubernetes provider, all as one assumed role"
}

define "component" {
  input "account" {
    type        = any
    description = "one entry of global.accounts"
  }
  input "role_arn" {
    type        = string
    description = "role assumed for state, AWS and Kubernetes; empty = ambient credentials (bootstrap only)"
    default     = ""
  }
  input "state_backend" {
    type        = string
    description = "s3, or local for bootstrap's first apply (the bucket it creates does not exist yet)"
    default     = "s3"
  }
  input "state_bucket" {
    type        = string
    description = "S3 state bucket"
  }
  input "state_key_prefix" {
    type        = string
    description = "key prefix inside the bucket"
    default     = "stacks/by-id"
  }
  input "providers" {
    type        = any
    description = "map provider name -> { source, version }"
  }
  input "tofu_version" {
    type        = string
    description = "exact OpenTofu version"
  }
  input "default_tags" {
    type        = map(string)
    description = "aws provider default_tags"
    default     = {}
  }
  input "kubernetes" {
    type        = bool
    description = "emit a kubernetes provider pointed at the spoke cluster"
    default     = false
  }
}
