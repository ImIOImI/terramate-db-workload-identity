// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_iam_role" "db_admin" {
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "pods.eks.amazonaws.com"
        }
        Action = [
          "sts:AssumeRole",
          "sts:TagSession",
        ]
      },
    ]
  })
  name = "tmdb-dev-orders-db-admin"
}
resource "aws_iam_role_policy" "read_master_secret" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
        ]
        Resource = var.master_secret_arn
      },
    ]
  })
  role = aws_iam_role.db_admin.id
}
resource "kubernetes_namespace_v1" "db_admin" {
  metadata {
    name = "tmdb-dev-orders-db-admin"
  }
}
resource "kubernetes_service_account_v1" "db_admin" {
  metadata {
    name      = "db-admin"
    namespace = kubernetes_namespace_v1.db_admin.metadata[0].name
  }
}
resource "aws_eks_pod_identity_association" "db_admin" {
  cluster_name    = "tmhs-eks-dev"
  namespace       = kubernetes_namespace_v1.db_admin.metadata[0].name
  role_arn        = aws_iam_role.db_admin.arn
  service_account = kubernetes_service_account_v1.db_admin.metadata[0].name
}
resource "kubernetes_job_v1" "db_users" {
  depends_on = [
    aws_eks_pod_identity_association.db_admin,
    aws_iam_role_policy.read_master_secret,
  ]
  wait_for_completion = true
  metadata {
    name      = "db-users-255a7fd1"
    namespace = kubernetes_namespace_v1.db_admin.metadata[0].name
  }
  spec {
    backoff_limit = 4
    template {
      metadata {
      }
      spec {
        restart_policy       = "Never"
        service_account_name = kubernetes_service_account_v1.db_admin.metadata[0].name
        container {
          args = [
            "apk add --no-cache aws-cli jq >/dev/null\nsecret=$(aws secretsmanager get-secret-value --secret-id \"$MASTER_SECRET_ARN\" --query SecretString --output text)\nexport PGUSER=$(echo \"$secret\" | jq -r .username)\nexport PGPASSWORD=$(echo \"$secret\" | jq -r .password)\nfor u in $IAM_USERS; do\n  psql -v ON_ERROR_STOP=1 -v u=\"$u\" <<'SQL'\nSELECT format('CREATE ROLE %I LOGIN', :'u') WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'u') \\gexec\nSELECT format('GRANT rds_iam TO %I', :'u') \\gexec\nSELECT format('GRANT CONNECT ON DATABASE %I TO %I', current_database(), :'u') \\gexec\nSELECT format('GRANT USAGE, CREATE ON SCHEMA public TO %I', :'u') \\gexec\nSQL\n  echo \"ready: $u\"\ndone\n",
          ]
          command = [
            "/bin/sh",
            "-ec",
          ]
          image = "postgres:17-alpine"
          name  = "psql"
          env {
            name  = "AWS_REGION"
            value = "us-east-1"
          }
          env {
            name  = "MASTER_SECRET_ARN"
            value = var.master_secret_arn
          }
          env {
            name  = "IAM_USERS"
            value = "orders_api"
          }
          env {
            name  = "PGHOST"
            value = var.db_address
          }
          env {
            name  = "PGPORT"
            value = tostring(var.db_port)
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
  timeouts {
    create = "10m"
    update = "10m"
  }
}
