define "bundle" "metadata" {
  class       = "account-bootstrap"
  version     = "0.1.0"
  name        = "Account bootstrap"
  description = "This project's IAM and state in one spoke account, separate from terramate-eks-hubspoke's. Applied once per account with admin credentials."
}

define "bundle" "environments" {
  required = true
}

define "bundle" {
  alias = "bootstrap-${bundle.environment.id}"

  input "state_backend" {
    type        = string
    description = "local for the first apply, s3 after migrating into the bucket it created (README: Bootstrap)"
    default     = "local"
  }
}

# Runs on ambient admin credentials, never on hubspoke's tmhs-deploy, and is
# excluded from `make deploy` by tag.
define bundle stack "bootstrap" {
  metadata {
    path        = "/infra/${bundle.environment.id}/bootstrap"
    name        = "bootstrap-${bundle.environment.id}"
    description = "tmdb state bucket, tmdb-deploy role, pod boundary, EKS access entry"
    tags = tm_concat(
      ["bootstrap", "env-${bundle.environment.id}"],
      global.accounts[bundle.environment.id].endpoint != "" ? ["local"] : [],
    )
  }

  component "bootstrap" {
    source = "/components/account-bootstrap"
    inputs {
      account         = global.accounts[bundle.environment.id]
      env             = bundle.environment.id
      prefix          = global.project_prefix
      platform_prefix = global.hubspoke_prefix
      project         = "terramate-db-workload-identity"
    }
  }

  component "providers" {
    source = "/components/providers"
    inputs {
      account       = global.accounts[bundle.environment.id]
      state_bucket  = global.accounts[bundle.environment.id].state_bucket
      state_backend = bundle.input.state_backend.value
      providers     = { aws = global.terraform.providers.aws }
      tofu_version  = global.tofu_version
      default_tags  = { Project = "terramate-db-workload-identity", Env = bundle.environment.id }
    }
  }
}
