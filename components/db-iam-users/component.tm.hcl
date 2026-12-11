define "component" "metadata" {
  class       = "components/db-iam-users"
  version     = "0.1.0"
  name        = "db-iam-users"
  description = "In-cluster Job that creates rds_iam login roles using the Secrets Manager master password; runs as aws_iam_role.pod (pod-identity component)"
}

define "component" {
  input "identifier" {
    type        = string
    description = "RDS instance identifier; names the namespace and job"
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
  input "local_aws_config" {
    type        = bool
    description = "MiniStack env: mount the pod-identity shim's AWS config and point the AWS CLI at MiniStack"
    default     = false
  }
}
