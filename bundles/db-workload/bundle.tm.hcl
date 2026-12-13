define "bundle" "metadata" {
  class       = "db-workload"
  version     = "0.2.0"
  name        = "Database workload"
  description = "A service's AWS side (IAM role, Pod Identity, namespace) plus the kustomize component that points its manifests at a postgres-db database. Fanned out per environment."
}

define "bundle" "environments" {
  required = true
}

define "bundle" {
  alias = "${bundle.input.name.value}-${bundle.environment.id}"

  input "name" {
    type        = string
    description = "service name: service/<name>/, its namespace, ServiceAccount and Deployment"
  }
  input "database" {
    type        = string
    description = "postgres-db instance (its `name`) under the same service"
  }
  input "db_user" {
    type        = string
    description = "PostgreSQL role to log in as; must be in that postgres-db instance's iam_users"
  }
  input "image" {
    type        = string
    description = "image repository"
  }
  input "image_tag" {
    type        = string
    description = "image tag; = service/<name>/src/VERSION"
  }
}

# Stack ids are derived from paths (make/stack-ids.conf, seeded by
# `make stacks`), which is how from_stack_id below finds the database's
# instance stack: service/<svc>/infra/<env>/db/<db>/instance -> <svc>-<env>-db-<db>-instance.
define bundle stack "workload" {
  metadata {
    path        = "/service/${bundle.input.name.value}/infra/${bundle.environment.id}/workload"
    name        = "${bundle.input.name.value}-workload-${bundle.environment.id}"
    description = "${bundle.input.name.value}: IAM role + Pod Identity + namespace; generates overlay/ for kustomize/${bundle.environment.id}"
    tags = tm_concat(
      ["workload", "service-${bundle.input.name.value}", "env-${bundle.environment.id}"],
      global.accounts[bundle.environment.id].endpoint != "" ? ["local"] : [],
    )
    # The db user must exist before the first login.
    after = ["tag:env-${bundle.environment.id}:db-${bundle.input.database.value}:db-users"]
  }

  component "db" {
    source = "/components/db-connection"
    inputs {
      instance_stack_id = "${bundle.input.name.value}-${bundle.environment.id}-db-${bundle.input.database.value}-instance"
    }
  }

  component "namespace" {
    source = "/components/service-namespace"
    inputs {
      name = bundle.input.name.value
      # Local envs have no association; their credentials shim Secret needs the namespace first.
      depends_on = global.accounts[bundle.environment.id].endpoint == "" ? ["aws_eks_pod_identity_association.pod"] : []
    }
  }

  component "identity" {
    source = "/components/pod-identity"
    inputs {
      role_name            = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.name.value}"
      account              = global.accounts[bundle.environment.id]
      namespace            = bundle.input.name.value
      service_account      = bundle.input.name.value
      namespace_resource   = "kubernetes_namespace_v1.service"
      permissions_boundary = global.accounts[bundle.environment.id].pod_boundary_arn
    }
  }

  component "db-access" {
    source = "/components/db-access-policy"
    inputs {
      account       = global.accounts[bundle.environment.id]
      db_identifier = "${global.project_prefix}-${bundle.environment.id}-${bundle.input.database.value}"
      db_user       = bundle.input.db_user.value
    }
  }

  component "overlay" {
    source = "/components/workload-overlay"
    inputs {
      name      = bundle.input.name.value
      database  = bundle.input.database.value
      db_user   = bundle.input.db_user.value
      image     = global.accounts[bundle.environment.id].endpoint != "" ? bundle.input.name.value : bundle.input.image.value
      image_tag = global.accounts[bundle.environment.id].endpoint != "" ? "local" : bundle.input.image_tag.value
      local     = global.accounts[bundle.environment.id].endpoint != ""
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
      default_tags = { Project = "terramate-db-workload-identity", Env = bundle.environment.id, Service = bundle.input.name.value }
      kubernetes   = true
    }
  }
}
