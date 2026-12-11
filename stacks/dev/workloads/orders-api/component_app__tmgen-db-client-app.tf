// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = "orders-api"
  }
}
resource "kubernetes_service_account_v1" "app" {
  metadata {
    name      = "orders-api"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }
}
resource "kubernetes_deployment_v1" "app" {
  depends_on = [
    aws_eks_pod_identity_association.workload,
  ]
  metadata {
    labels = {
      app = "orders-api"
    }
    name      = "orders-api"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }
  spec {
    replicas = 1
    selector {
      match_labels = {
        app = "orders-api"
      }
    }
    template {
      metadata {
        labels = {
          app = "orders-api"
        }
      }
      spec {
        service_account_name = kubernetes_service_account_v1.app.metadata[0].name
        container {
          args = [
            "apk add --no-cache aws-cli >/dev/null\nwhile true; do\n  export PGPASSWORD=$(aws rds generate-db-auth-token --hostname \"$PGHOST\" --port \"$PGPORT\" --username \"$PGUSER\" --region \"$AWS_REGION\")\n  psql -v ON_ERROR_STOP=1 -qAt \\\n    -c \"CREATE TABLE IF NOT EXISTS heartbeats (pod text, at timestamptz DEFAULT now())\" \\\n    -c \"INSERT INTO heartbeats (pod) VALUES ('$HOSTNAME')\" \\\n    -c \"SELECT 'connected as ' || current_user || ', heartbeats=' || count(*) FROM heartbeats\"\n  sleep 30\ndone\n",
          ]
          command = [
            "/bin/sh",
            "-ec",
          ]
          image = "postgres:17-alpine"
          name  = "app"
          env {
            name  = "AWS_REGION"
            value = "us-east-1"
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
            name  = "PGUSER"
            value = "orders_api"
          }
          env {
            name  = "PGSSLMODE"
            value = "require"
          }
        }
      }
    }
  }
}
