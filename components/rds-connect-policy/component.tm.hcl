define "component" "metadata" {
  class       = "components/rds-connect-policy"
  version     = "0.1.0"
  name        = "rds-connect-policy"
  description = "rds-db:connect for one database user, attached to aws_iam_role.pod"
}

# Needs aws_iam_role.pod (pod-identity) and var.db_resource_id (db-connection).
define "component" {
  input "account_id" {
    type        = string
    description = "AWS account id of the database"
  }
  input "region" {
    type        = string
    description = "AWS region of the database"
  }
  input "db_user" {
    type        = string
    description = "PostgreSQL role the pod may log in as"
  }
}
