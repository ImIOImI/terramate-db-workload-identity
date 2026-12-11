define "component" "metadata" {
  class       = "components/workload-overlay"
  version     = "0.1.0"
  name        = "workload-overlay"
  description = "Generates overlay/: a kustomize Component that pins the image and wires the Deployment to its db-<database> ConfigMap and database user"
}

define "component" {
  input "name" {
    type        = string
    description = "service name: the Deployment and container `app` to patch"
  }
  input "database" {
    type        = string
    description = "postgres-db instance name (ConfigMap db-<database>)"
  }
  input "db_user" {
    type        = string
    description = "PostgreSQL role to log in as"
  }
  input "image" {
    type        = string
    description = "image repository"
  }
  input "image_tag" {
    type        = string
    description = "image tag"
  }
  input "local" {
    type        = bool
    description = "MiniStack env: never pull, mount the pod-identity shim's AWS config, point the SDK at MiniStack"
    default     = false
  }
}
