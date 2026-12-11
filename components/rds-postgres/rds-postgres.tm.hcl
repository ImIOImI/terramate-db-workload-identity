generate_hcl "_tmgen-rds-postgres.tf" {
  content {
    data "aws_eks_cluster" "target" {
      name = component.input.cluster_name.value
    }

    # The cluster's own subnets: hubspoke builds it on its private subnets.
    resource "aws_db_subnet_group" "this" {
      name       = component.input.identifier.value
      subnet_ids = data.aws_eks_cluster.target.vpc_config[0].subnet_ids
    }

    resource "aws_security_group" "db" {
      name        = "${component.input.identifier.value}-db"
      description = "PostgreSQL access for pods on ${component.input.cluster_name.value}"
      vpc_id      = data.aws_eks_cluster.target.vpc_config[0].vpc_id
    }

    # hubspoke node groups set no launch-template security groups, so EKS puts
    # nodes (and therefore VPC-CNI pods) in the cluster security group.
    resource "aws_vpc_security_group_ingress_rule" "from_cluster" {
      security_group_id            = aws_security_group.db.id
      referenced_security_group_id = data.aws_eks_cluster.target.vpc_config[0].cluster_security_group_id
      ip_protocol                  = "tcp"
      from_port                    = 5432
      to_port                      = 5432
    }
  }
}

generate_hcl "_tmgen-rds-instance.tf" {
  condition = component.input.local.value == false
  lets {
    size = tm_merge(tm_try(component.input.sizes.value[component.input.size.value], {}), component.input.overrides.value)
  }
  assert {
    assertion = tm_contains(tm_keys(component.input.sizes.value), component.input.size.value)
    message   = "unknown database size \"${component.input.size.value}\"; valid sizes: ${tm_join(", ", tm_keys(component.input.sizes.value))}"
  }
  content {
    resource "aws_db_instance" "this" {
      identifier     = component.input.identifier.value
      engine         = "postgres"
      engine_version = component.input.engine_version.value
      instance_class = let.size.instance_class
      db_name        = component.input.db_name.value

      allocated_storage     = let.size.storage_gb
      max_allocated_storage = let.size.max_storage_gb
      storage_type          = "gp3"
      storage_encrypted     = true
      multi_az              = let.size.multi_az

      performance_insights_enabled = let.size.performance_insights

      db_subnet_group_name   = aws_db_subnet_group.this.name
      vpc_security_group_ids = [aws_security_group.db.id]
      publicly_accessible    = false

      iam_database_authentication_enabled = true

      # Master password lives only in Secrets Manager; the db-users job reads it.
      username                    = "dbadmin"
      manage_master_user_password = true

      backup_retention_period   = let.size.backup_retention_days
      apply_immediately         = true
      deletion_protection       = let.size.deletion_protection
      skip_final_snapshot       = !let.size.final_snapshot
      final_snapshot_identifier = let.size.final_snapshot ? "${component.input.identifier.value}-final" : null
    }

    locals {
      master_secret_arn = aws_db_instance.this.master_user_secret[0].secret_arn
    }
  }
}

# MiniStack implements ManageMasterUserPassword for clusters only, so local
# envs generate the password and store it in the same secret shape
# ({username, password}) the db-users job reads.
generate_hcl "_tmgen-rds-instance.tf" {
  condition = component.input.local.value
  lets {
    size = tm_merge(tm_try(component.input.sizes.value[component.input.size.value], {}), component.input.overrides.value)
  }
  assert {
    assertion = tm_contains(tm_keys(component.input.sizes.value), component.input.size.value)
    message   = "unknown database size \"${component.input.size.value}\"; valid sizes: ${tm_join(", ", tm_keys(component.input.sizes.value))}"
  }
  content {
    resource "random_password" "master" {
      length  = 32
      special = false
    }

    resource "aws_secretsmanager_secret" "master" {
      name_prefix = "${component.input.identifier.value}-master-"
    }

    resource "aws_secretsmanager_secret_version" "master" {
      secret_id     = aws_secretsmanager_secret.master.id
      secret_string = jsonencode({ username = "dbadmin", password = random_password.master.result })
    }

    resource "aws_db_instance" "this" {
      identifier     = component.input.identifier.value
      engine         = "postgres"
      engine_version = component.input.engine_version.value
      instance_class = let.size.instance_class
      db_name        = component.input.db_name.value

      allocated_storage     = let.size.storage_gb
      max_allocated_storage = let.size.max_storage_gb
      storage_type          = "gp3"
      storage_encrypted     = true
      multi_az              = let.size.multi_az

      performance_insights_enabled = let.size.performance_insights

      db_subnet_group_name   = aws_db_subnet_group.this.name
      vpc_security_group_ids = [aws_security_group.db.id]
      publicly_accessible    = false

      iam_database_authentication_enabled = true

      username = "dbadmin"
      password = random_password.master.result

      backup_retention_period   = let.size.backup_retention_days
      apply_immediately         = true
      deletion_protection       = let.size.deletion_protection
      skip_final_snapshot       = !let.size.final_snapshot
      final_snapshot_identifier = let.size.final_snapshot ? "${component.input.identifier.value}-final" : null
    }

    locals {
      master_secret_arn = aws_secretsmanager_secret_version.master.secret_arn
    }
  }
}

generate_hcl "_tmgen-sharing-outputs.tm.hcl" {
  content {
    output "db_address" {
      backend = "default"
      value   = aws_db_instance.this.address
    }
    output "db_port" {
      backend = "default"
      value   = aws_db_instance.this.port
    }
    output "db_name" {
      backend = "default"
      value   = aws_db_instance.this.db_name
    }
    output "db_resource_id" {
      backend = "default"
      value   = aws_db_instance.this.resource_id
    }
    output "master_secret_arn" {
      backend = "default"
      value   = local.master_secret_arn
    }
  }
}
