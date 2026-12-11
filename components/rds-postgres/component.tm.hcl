define "component" "metadata" {
  class       = "components/rds-postgres"
  version     = "0.2.0"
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
  input "size" {
    type        = string
    description = "t-shirt size: a key of `sizes`"
    default     = "s"
  }
  input "overrides" {
    type        = any
    description = "per-field overrides on top of the size, e.g. { instance_class = \"db.t4g.medium\" }"
    default     = {}
  }
  # The presets. Graviton classes, gp3, storage autoscaling up to
  # max_storage_gb. m and up are production-shaped: Multi-AZ, Performance
  # Insights, deletion protection and a final snapshot on destroy.
  input "sizes" {
    type        = any
    description = "size name -> RDS settings; override to supply your own presets"
    default = {
      xs = {
        instance_class        = "db.t4g.micro"
        storage_gb            = 20
        max_storage_gb        = 50
        multi_az              = false
        backup_retention_days = 1
        performance_insights  = false
        deletion_protection   = false
        final_snapshot        = false
      }
      s = {
        instance_class        = "db.t4g.small"
        storage_gb            = 20
        max_storage_gb        = 100
        multi_az              = false
        backup_retention_days = 3
        performance_insights  = false
        deletion_protection   = false
        final_snapshot        = false
      }
      m = {
        instance_class        = "db.m7g.large"
        storage_gb            = 100
        max_storage_gb        = 500
        multi_az              = true
        backup_retention_days = 7
        performance_insights  = true
        deletion_protection   = true
        final_snapshot        = true
      }
      l = {
        instance_class        = "db.r7g.xlarge"
        storage_gb            = 250
        max_storage_gb        = 1000
        multi_az              = true
        backup_retention_days = 14
        performance_insights  = true
        deletion_protection   = true
        final_snapshot        = true
      }
      xl = {
        instance_class        = "db.r7g.4xlarge"
        storage_gb            = 500
        max_storage_gb        = 2000
        multi_az              = true
        backup_retention_days = 35
        performance_insights  = true
        deletion_protection   = true
        final_snapshot        = true
      }
    }
  }
  input "local" {
    type        = bool
    description = "MiniStack env (see the local instance variant)"
    default     = false
  }
}
