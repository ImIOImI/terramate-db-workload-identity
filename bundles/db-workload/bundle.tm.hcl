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
    description = "orders-api image (app/); pinned to app/VERSION"
  }
  input "image_pull_policy" {
    type        = string
    description = "Never on MiniStack, where make ci-image imports the image straight into k3s"
    default     = "IfNotPresent"
  }
}

define bundle stack "app" {
  metadata {
    path        = "/stacks/${bundle.environment.id}/workloads/${bundle.input.name.value}"
    name        = "workload-${bundle.input.name.value}-${bundle.environment.id}"
    description = "${bundle.input.name.value} -> ${bundle.input.database.value} via Pod Identity + RDS IAM auth"
    tags = tm_concat(
      ["workload", "app-${bundle.input.name.value}", "env-${bundle.environment.id}"],
      global.accounts[bundle.environment.id].endpoint != "" ? ["local"] : [],
    )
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
    source = "/components/pod-identity"
    inputs {
      role_name            = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}"
      account              = global.accounts[bundle.environment.id]
      namespace            = bundle.input.name.value
      service_account      = bundle.input.name.value
      namespace_resource   = "kubernetes_namespace_v1.app"
      permissions_boundary = global.accounts[bundle.environment.id].pod_boundary_arn
    }
  }

  # Requires var.db_resource_id (db component) and aws_iam_role.pod (identity).
  component "rds-connect" {
    source = "/components/rds-connect-policy"
    inputs {
      account_id = global.accounts[bundle.environment.id].account_id
      region     = global.accounts[bundle.environment.id].region
      db_user    = bundle.input.db_user.value
    }
  }

  component "app" {
    source = "/components/orders-api-app"
    inputs {
      name              = bundle.input.name.value
      namespace         = bundle.input.name.value
      service_account   = bundle.input.name.value
      region            = global.accounts[bundle.environment.id].region
      db_user           = bundle.input.db_user.value
      image             = bundle.input.image.value
      image_pull_policy = bundle.input.image_pull_policy.value
      replicas          = bundle.input.replicas.value
      local_aws_config  = global.accounts[bundle.environment.id].endpoint != ""
    }
  }

  component "providers" {
    source = "/components/providers"
    inputs {
      account      = global.accounts[bundle.environment.id]
      providers    = { aws = global.terraform.providers.aws, kubernetes = global.terraform.providers.kubernetes }
      tofu_version = global.tofu_version
      role_arn     = global.accounts[bundle.environment.id].deploy_role_arn
      state_bucket = global.accounts[bundle.environment.id].state_bucket
      default_tags = { Project = "terramate-db-workload-identity", Env = bundle.environment.id, App = bundle.input.name.value }
      kubernetes   = true
    }
  }
}
