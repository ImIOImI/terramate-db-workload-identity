define "bundle" "metadata" {
  class       = "db-workload"
  version     = "0.1.0"
  name        = "Database workload"
  description = "A spoke workload that authenticates to a postgres-db bundle's database with EKS Pod Identity + RDS IAM auth. Fanned out per environment."
}

define "bundle" "environments" {
  required = true
}

define "bundle" {
  alias = "${bundle.input.name.value}-${bundle.environment.id}"

  input "name" {
    type        = string
    description = "app name; also the namespace and ServiceAccount"
  }
  input "database" {
    type        = string
    description = "name of the postgres-db bundle instance to connect to (its `name` input)"
  }
  input "db_user" {
    type        = string
    description = "PostgreSQL role to log in as; must be in that postgres-db instance's iam_users"
  }
  input "replicas" {
    type        = number
    description = "Deployment replicas"
    default     = 1
  }
  input "image" {
    type        = string
    description = "alpine-based psql image"
    default     = "postgres:17-alpine"
  }
}

define bundle stack "app" {
  metadata {
    path        = "/stacks/${bundle.environment.id}/workloads/${bundle.input.name.value}"
    name        = "workload-${bundle.input.name.value}-${bundle.environment.id}"
    description = "${bundle.input.name.value} -> ${bundle.input.database.value} via Pod Identity + RDS IAM auth"
    tags        = ["workload", "app-${bundle.input.name.value}", "env-${bundle.environment.id}"]
    # The db user must exist before the first login.
    after = ["tag:env-${bundle.environment.id}:db-${bundle.input.database.value}:db-users"]
  }

  component "db" {
    source = "/components/db-connection"
    inputs {
      instance_stack_id = "${bundle.environment.id}-db-${bundle.input.database.value}-instance"
    }
  }

  component "identity" {
    source = "/components/pod-identity-db-access"
    inputs {
      role_name       = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}"
      cluster_name    = global.accounts[bundle.environment.id].cluster_name
      namespace       = bundle.input.name.value
      service_account = bundle.input.name.value
      account_id      = global.accounts[bundle.environment.id].account_id
      region          = global.accounts[bundle.environment.id].region
      db_user         = bundle.input.db_user.value
    }
  }

  component "app" {
    source = "/components/db-client-app"
    inputs {
      name            = bundle.input.name.value
      namespace       = bundle.input.name.value
      service_account = bundle.input.name.value
      region          = global.accounts[bundle.environment.id].region
      db_user         = bundle.input.db_user.value
      image           = bundle.input.image.value
      replicas        = bundle.input.replicas.value
      depends_on      = ["aws_eks_pod_identity_association.workload"]
    }
  }

  component "providers" {
    source = "/components/providers"
    inputs {
      account          = global.accounts[bundle.environment.id]
      providers        = global.terraform.providers
      tofu_version     = global.tofu_version
      state_key_prefix = global.project_prefix
      default_tags     = { Project = "terramate-db-workload-identity", Env = bundle.environment.id, App = bundle.input.name.value }
      kubernetes       = true
    }
  }
}
