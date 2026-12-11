define "component" "metadata" {
  class       = "components/db-iam-users"
  version     = "0.1.0"
  name        = "db-iam-users"
  description = "In-cluster Job (itself on Pod Identity) that creates rds_iam login roles using the Secrets Manager master password"
}

define "component" {
  input "identifier" {
    type        = string
    description = "RDS instance identifier; names the namespace, role and job"
  }
  input "cluster_name" {
    type        = string
    description = "spoke EKS cluster the job runs on"
  }
  input "region" {
    type        = string
    description = "AWS region"
  }
  input "iam_users" {
    type        = any
    description = "list of PostgreSQL role names to create with GRANT rds_iam"
  }
  input "instance_stack_id" {
    type        = string
    description = "stack id of the db instance stack (outputs-sharing producer)"
  }
  input "image" {
    type        = string
    description = "container image with psql (alpine-based; aws-cli + jq are added at start)"
  }
}
