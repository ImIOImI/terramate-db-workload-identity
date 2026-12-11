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
    resource "aws_iam_role_policy" "read_master_secret" {
      role = aws_iam_role.pod.id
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

    # Name carries a hash of the user list so adding a user creates a new Job.
    resource "kubernetes_job_v1" "db_users" {
      metadata {
        name      = "db-users-${tm_substr(tm_sha1(tm_jsonencode(component.input.iam_users.value)), 0, 8)}"
        namespace = kubernetes_namespace_v1.db_admin.metadata[0].name
      }
      spec {
        backoff_limit = 4
        template {
          metadata {
            annotations = {
              "tmdb.io/pod-identity" = local.pod_identity_ready
            }
          }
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
              tm_dynamic "env" {
                for_each = {
                  AWS_REGION        = component.input.region.value
                  MASTER_SECRET_ARN = tm_hcl_expression("var.master_secret_arn")
                  IAM_USERS         = tm_join(" ", component.input.iam_users.value)
                  PGHOST            = tm_hcl_expression("var.db_address")
                  PGPORT            = tm_hcl_expression("tostring(var.db_port)")
                  PGDATABASE        = tm_hcl_expression("var.db_name")
                  PGSSLMODE         = "require"
                }
                iterator = e
                attributes = {
                  name  = e.key
                  value = e.value
                }
              }
              tm_dynamic "env" {
                condition = component.input.local_aws_config.value
                for_each = {
                  AWS_CONFIG_FILE  = "/var/run/aws/config"
                  AWS_ENDPOINT_URL = tm_hcl_expression("var.ministack_internal_endpoint")
                }
                iterator = e
                attributes = {
                  name  = e.key
                  value = e.value
                }
              }
              tm_dynamic "volume_mount" {
                condition = component.input.local_aws_config.value
                attributes = {
                  name       = "aws-config"
                  mount_path = "/var/run/aws"
                  read_only  = true
                }
              }
            }
            tm_dynamic "volume" {
              condition = component.input.local_aws_config.value
              content {
                name = "aws-config"
                secret {
                  secret_name = "db-admin-aws-config"
                }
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
      depends_on = [aws_iam_role_policy.read_master_secret]
    }
  }
}
