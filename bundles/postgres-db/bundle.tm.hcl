define "bundle" "metadata" {
  class       = "postgres-db"
  version     = "0.1.0"
  name        = "PostgreSQL database"
  description = "RDS PostgreSQL with IAM auth on a hubspoke spoke, plus the rds_iam login roles workloads use. Fanned out per environment."
}

define "bundle" "environments" {
  required = true
}

define "bundle" {
  alias = "${bundle.input.name.value}-${bundle.environment.id}"

  input "service" {
    type        = string
    description = "owning service: stacks live under service/<service>/infra/<env>/db/<name>"
  }
  input "name" {
    type        = string
    description = "database name; also keys the stack paths, ids and tags (db-<name>) that db-workload bundles bind to"
  }
  input "iam_users" {
    type        = any
    description = "PostgreSQL roles to create with GRANT rds_iam; each db-workload's db_user must be listed here"
  }
  input "engine_version" {
    type        = string
    description = "PostgreSQL engine version"
    default     = "17.6"
  }
  input "instance_class" {
    type        = string
    description = "RDS instance class"
    default     = "db.t4g.micro"
  }
  input "allocated_storage" {
    type        = number
    description = "storage in GiB"
    default     = 20
  }
  input "backup_retention_days" {
    type        = number
    description = "automated backup retention"
    default     = 1
  }
  input "admin_image" {
    type        = string
    description = "psql image for the db-users job"
    default     = "postgres:17-alpine"
  }
}

# Stack ids are their paths with "/" -> "-" (make/seed-ids.sh), so the
# from_stack_id values below and in db-workload are derived, not wired.

define bundle stack "instance" {
  metadata {
    path        = "/service/${bundle.input.service.value}/infra/${bundle.environment.id}/db/${bundle.input.name.value}/instance"
    name        = "db-${bundle.input.name.value}-instance-${bundle.environment.id}"
    description = "RDS PostgreSQL ${bundle.input.name.value} on ${global.accounts[bundle.environment.id].cluster_name}"
    tags = tm_concat(
      ["db", "db-instance", "db-${bundle.input.name.value}", "service-${bundle.input.service.value}", "env-${bundle.environment.id}"],
      global.accounts[bundle.environment.id].endpoint != "" ? ["local"] : [],
    )
    # tmdb-deploy and its state bucket come from this account's bootstrap.
    after = ["tag:env-${bundle.environment.id}:bootstrap"]
  }

  component "rds" {
    source = "/components/rds-postgres"
    inputs {
      identifier            = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}"
      db_name               = bundle.input.name.value
      cluster_name          = global.accounts[bundle.environment.id].cluster_name
      engine_version        = bundle.input.engine_version.value
      instance_class        = bundle.input.instance_class.value
      allocated_storage     = bundle.input.allocated_storage.value
      backup_retention_days = bundle.input.backup_retention_days.value
      local                 = global.accounts[bundle.environment.id].endpoint != ""
    }
  }

  component "overlay" {
    source = "/components/db-overlay"
    inputs {
      name       = bundle.input.name.value
      identifier = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}"
      region     = global.accounts[bundle.environment.id].region
    }
  }

  component "providers" {
    source = "/components/providers"
    inputs {
      account = global.accounts[bundle.environment.id]
      providers = tm_merge(
        { aws = global.terraform.providers.aws },
        global.accounts[bundle.environment.id].endpoint != "" ? { random = global.terraform.providers.random } : {},
      )
      tofu_version = global.tofu_version
      role_arn     = global.accounts[bundle.environment.id].deploy_role_arn
      state_bucket = global.accounts[bundle.environment.id].state_bucket
      default_tags = { Project = "terramate-db-workload-identity", Env = bundle.environment.id, Database = bundle.input.name.value }
    }
  }
}

define bundle stack "users" {
  metadata {
    path        = "/service/${bundle.input.service.value}/infra/${bundle.environment.id}/db/${bundle.input.name.value}/users"
    name        = "db-${bundle.input.name.value}-users-${bundle.environment.id}"
    description = "rds_iam login roles on ${bundle.input.name.value}"
    tags = tm_concat(
      ["db", "db-users", "db-${bundle.input.name.value}", "service-${bundle.input.service.value}", "env-${bundle.environment.id}"],
      global.accounts[bundle.environment.id].endpoint != "" ? ["local"] : [],
    )
    after = ["tag:env-${bundle.environment.id}:db-${bundle.input.name.value}:db-instance"]
  }

  component "users" {
    source = "/components/db-iam-users"
    inputs {
      identifier        = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}"
      region            = global.accounts[bundle.environment.id].region
      iam_users         = bundle.input.iam_users.value
      instance_stack_id = "service-${bundle.input.service.value}-infra-${bundle.environment.id}-db-${bundle.input.name.value}-instance"
      image             = bundle.input.admin_image.value
      local_aws_config  = global.accounts[bundle.environment.id].endpoint != ""
    }
  }

  # The Job's own identity: may read the master secret, nothing else.
  component "identity" {
    source = "/components/pod-identity"
    inputs {
      role_name            = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}-db-admin"
      account              = global.accounts[bundle.environment.id]
      namespace            = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}-db-admin"
      service_account      = "db-admin"
      permissions_boundary = global.accounts[bundle.environment.id].pod_boundary_arn
      namespace_resource   = "kubernetes_namespace_v1.db_admin"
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
      default_tags = { Project = "terramate-db-workload-identity", Env = bundle.environment.id, Database = bundle.input.name.value }
      kubernetes   = true
    }
  }
}
