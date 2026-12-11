define "component" "metadata" {
  class       = "components/db-overlay"
  version     = "0.1.0"
  name        = "db-overlay"
  description = "Generates overlay/: a kustomize Component with ConfigMap db-<name> (which instance, which database) for services' kustomize/<env>"
}

define "component" {
  input "name" {
    type        = string
    description = "database name; the ConfigMap is db-<name>"
  }
  input "identifier" {
    type        = string
    description = "RDS instance identifier"
  }
  input "region" {
    type        = string
    description = "AWS region"
  }
}
