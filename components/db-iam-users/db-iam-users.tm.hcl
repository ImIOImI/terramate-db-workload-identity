generate_hcl "_tmgen-sharing-inputs.tm.hcl" {
  content {
    input "db_address" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.db_address.value
      mock          = "mock.rds.example.com"
    }
    input "db_port" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.db_port.value
      mock          = 5432
    }
    input "db_name" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.db_name.value
      mock          = "mock"
    }
    input "master_secret_arn" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.master_secret_arn.value
      mock          = "arn:aws:secretsmanager:us-east-1:000000000000:secret:mock"
    }
  }
}

generate_hcl "_tmgen-db-iam-users.tf" {
  lets {
    name = "${component.input.identifier.value}-db-admin"
  }
  content {
    resource "aws_iam_role" "db_admin" {
      name = let.name
      assume_role_policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect    = "Allow"
          Principal = { Service = "pods.eks.amazonaws.com" }
          Action    = ["sts:AssumeRole", "sts:TagSession"]
        }]
      })
    }

    resource "aws_iam_role_policy" "read_master_secret" {
      role = aws_iam_role.db_admin.id
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect   = "Allow"
          Action   = ["secretsmanager:GetSecretValue"]
          Resource = var.master_secret_arn
        }]
      })
    }

    resource "kubernetes_namespace_v1" "db_admin" {
      metadata {
        name = let.name
      }
    }

    resource "kubernetes_service_account_v1" "db_admin" {
      metadata {
        name      = "db-admin"
        namespace = kubernetes_namespace_v1.db_admin.metadata[0].name
      }
    }

    resource "aws_eks_pod_identity_association" "db_admin" {
      cluster_name    = component.input.cluster_name.value
      namespace       = kubernetes_namespace_v1.db_admin.metadata[0].name
      service_account = kubernetes_service_account_v1.db_admin.metadata[0].name
      role_arn        = aws_iam_role.db_admin.arn
    }

    # Name carries a hash of the user list so adding a user creates a new Job.
    resource "kubernetes_job_v1" "db_users" {
      metadata {
        name      = "db-users-${tm_substr(tm_sha1(tm_jsonencode(component.input.iam_users.value)), 0, 8)}"
        namespace = kubernetes_namespace_v1.db_admin.metadata[0].name
      }
      spec {
        backoff_limit = 4
        template {
          metadata {}
          spec {
            service_account_name = kubernetes_service_account_v1.db_admin.metadata[0].name
            restart_policy       = "Never"
            container {
              name    = "psql"
              image   = component.input.image.value
              command = ["/bin/sh", "-ec"]
              args = [<<-EOT
                apk add --no-cache aws-cli jq >/dev/null
                secret=$(aws secretsmanager get-secret-value --secret-id "$MASTER_SECRET_ARN" --query SecretString --output text)
                export PGUSER=$(echo "$secret" | jq -r .username)
                export PGPASSWORD=$(echo "$secret" | jq -r .password)
                for u in $IAM_USERS; do
                  psql -v ON_ERROR_STOP=1 -v u="$u" <<'SQL'
                SELECT format('CREATE ROLE %I LOGIN', :'u') WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'u') \gexec
                SELECT format('GRANT rds_iam TO %I', :'u') \gexec
                SELECT format('GRANT CONNECT ON DATABASE %I TO %I', current_database(), :'u') \gexec
                SELECT format('GRANT USAGE, CREATE ON SCHEMA public TO %I', :'u') \gexec
                SQL
                  echo "ready: $u"
                done
                EOT
              ]
              env {
                name  = "AWS_REGION"
                value = component.input.region.value
              }
              env {
                name  = "MASTER_SECRET_ARN"
                value = var.master_secret_arn
              }
              env {
                name  = "IAM_USERS"
                value = tm_join(" ", component.input.iam_users.value)
              }
              env {
                name  = "PGHOST"
                value = var.db_address
              }
              env {
                name  = "PGPORT"
                value = tm_hcl_expression("tostring(var.db_port)")
              }
              env {
                name  = "PGDATABASE"
                value = var.db_name
              }
              env {
                name  = "PGSSLMODE"
                value = "require"
              }
            }
          }
        }
      }
      wait_for_completion = true
      timeouts {
        create = "10m"
        update = "10m"
      }
      depends_on = [aws_eks_pod_identity_association.db_admin, aws_iam_role_policy.read_master_secret]
    }
  }
}
