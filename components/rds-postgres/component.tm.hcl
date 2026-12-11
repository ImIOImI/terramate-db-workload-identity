define "component" "metadata" {
  class       = "components/rds-postgres"
  version     = "0.1.0"
  name        = "rds-postgres"
  description = "RDS PostgreSQL with IAM database authentication, placed in a hubspoke spoke VPC"
}

define "component" {
  input "identifier" {
    type        = string
    description = "RDS instance identifier"
  }
  input "db_name" {
    type        = string
    description = "initial database name"
  }
  input "cluster_name" {
    type        = string
    description = "spoke EKS cluster whose VPC, private subnets and cluster security group the database joins"
  }
  input "engine_version" {
    type        = string
    description = "PostgreSQL engine version"
  }
  input "instance_class" {
    type        = string
    description = "RDS instance class"
  }
  input "allocated_storage" {
    type        = number
    description = "storage in GiB"
  }
  input "backup_retention_days" {
    type        = number
    description = "automated backup retention"
  }
  input "local" {
    type        = bool
    description = "MiniStack env (see the local instance variant)"
    default     = false
  }
}
