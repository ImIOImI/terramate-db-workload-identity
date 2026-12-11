define "component" "metadata" {
  class       = "components/db-access-policy"
  version     = "0.1.0"
  name        = "db-access-policy"
  description = "Lets aws_iam_role.pod find one RDS instance and log into it as one database user"
}

# Needs aws_iam_role.pod (pod-identity) and var.db_resource_id (db-connection).
define "component" {
  input "account" {
    type        = any
    description = "one entry of global.accounts"
  }
  input "db_identifier" {
    type        = string
    description = "RDS instance identifier (the pod resolves its endpoint at startup)"
  }
  input "db_user" {
    type        = string
    description = "PostgreSQL role the pod may log in as"
  }
}
