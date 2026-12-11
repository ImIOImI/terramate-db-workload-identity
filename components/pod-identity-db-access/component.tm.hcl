define "component" "metadata" {
  class       = "components/pod-identity-db-access"
  version     = "0.1.0"
  name        = "pod-identity-db-access"
  description = "IAM role allowed rds-db:connect as one database user, bound to a ServiceAccount via EKS Pod Identity"
}

define "component" {
  input "role_name" {
    type        = string
    description = "IAM role name"
  }
  input "cluster_name" {
    type        = string
    description = "spoke EKS cluster"
  }
  input "namespace" {
    type        = string
    description = "ServiceAccount namespace"
  }
  input "service_account" {
    type        = string
    description = "ServiceAccount name"
  }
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
    description = "PostgreSQL role the workload logs in as (must be in the postgres-db bundle's iam_users)"
  }
}
