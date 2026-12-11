define "component" "metadata" {
  class       = "components/providers"
  version     = "0.1.0"
  name        = "providers"
  description = "terraform block (pins + hubspoke S3 backend), aws provider via the hubspoke deploy role, optional kubernetes provider for the spoke cluster"
}

define "component" {
  input "account" {
    type        = any
    description = "one entry of global.accounts (region, cluster_name, deploy_role_arn, state_bucket, lock_table)"
  }
  input "providers" {
    type        = any
    description = "map provider name -> { source, version }"
  }
  input "tofu_version" {
    type        = string
    description = "exact OpenTofu version"
  }
  input "state_key_prefix" {
    type        = string
    description = "prefix inside the shared hubspoke state bucket, so keys never collide with hubspoke's"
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
