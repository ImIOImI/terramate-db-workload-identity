generate_hcl "_tmgen-rds-postgres.tf" {
  content {
    data "aws_eks_cluster" "target" {
      name = component.input.cluster_name.value
    }

    data "aws_subnets" "private" {
      filter {
        name   = "vpc-id"
        values = [data.aws_eks_cluster.target.vpc_config[0].vpc_id]
      }
      tags = {
        "kubernetes.io/role/internal-elb" = "1"
      }
    }

    resource "aws_db_subnet_group" "this" {
      name       = component.input.identifier.value
      subnet_ids = data.aws_subnets.private.ids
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

    resource "aws_db_instance" "this" {
      identifier     = component.input.identifier.value
      engine         = "postgres"
      engine_version = component.input.engine_version.value
      instance_class = component.input.instance_class.value
      db_name        = component.input.db_name.value

      allocated_storage = component.input.allocated_storage.value
      storage_type      = "gp3"
      storage_encrypted = true

      db_subnet_group_name   = aws_db_subnet_group.this.name
      vpc_security_group_ids = [aws_security_group.db.id]
      publicly_accessible    = false

      iam_database_authentication_enabled = true

      # Master password lives only in Secrets Manager; the db-users job reads it.
      username                    = "dbadmin"
      manage_master_user_password = true

      backup_retention_period = component.input.backup_retention_days.value
      apply_immediately       = true
      skip_final_snapshot     = true
      deletion_protection     = false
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
      value   = aws_db_instance.this.master_user_secret[0].secret_arn
    }
  }
}
