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

# Stack ids are seeded from paths by make/seed-ids.sh
# (/stacks/<env>/db/<name>/<label> -> <env>-db-<name>-<label>), so the
# from_stack_id values below and in db-workload are derived, not wired.

define bundle stack "instance" {
  metadata {
    path        = "/stacks/${bundle.environment.id}/db/${bundle.input.name.value}/instance"
    name        = "db-${bundle.input.name.value}-instance-${bundle.environment.id}"
    description = "RDS PostgreSQL ${bundle.input.name.value} on ${global.accounts[bundle.environment.id].cluster_name}"
    tags        = ["db", "db-instance", "db-${bundle.input.name.value}", "env-${bundle.environment.id}"]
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
    }
  }

  component "providers" {
    source = "/components/providers"
    inputs {
      account          = global.accounts[bundle.environment.id]
      providers        = { aws = global.terraform.providers.aws }
      tofu_version     = global.tofu_version
      state_key_prefix = global.project_prefix
      default_tags     = { Project = "terramate-db-workload-identity", Env = bundle.environment.id, Database = bundle.input.name.value }
    }
  }
}

define bundle stack "users" {
  metadata {
    path        = "/stacks/${bundle.environment.id}/db/${bundle.input.name.value}/users"
    name        = "db-${bundle.input.name.value}-users-${bundle.environment.id}"
    description = "rds_iam login roles on ${bundle.input.name.value}"
    tags        = ["db", "db-users", "db-${bundle.input.name.value}", "env-${bundle.environment.id}"]
    after       = ["tag:env-${bundle.environment.id}:db-${bundle.input.name.value}:db-instance"]
  }

  component "users" {
    source = "/components/db-iam-users"
    inputs {
      identifier        = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}"
      cluster_name      = global.accounts[bundle.environment.id].cluster_name
      region            = global.accounts[bundle.environment.id].region
      iam_users         = bundle.input.iam_users.value
      instance_stack_id = "${bundle.environment.id}-db-${bundle.input.name.value}-instance"
      image             = bundle.input.admin_image.value
    }
  }

  component "providers" {
    source = "/components/providers"
    inputs {
      account          = global.accounts[bundle.environment.id]
      providers        = global.terraform.providers
      tofu_version     = global.tofu_version
      state_key_prefix = global.project_prefix
      default_tags     = { Project = "terramate-db-workload-identity", Env = bundle.environment.id, Database = bundle.input.name.value }
      kubernetes       = true
    }
  }
}
