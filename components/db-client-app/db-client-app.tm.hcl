# Requires var.db_address / var.db_port / var.db_name from the db-connection
# component in the same stack.
generate_hcl "_tmgen-db-client-app.tf" {
  content {
    resource "kubernetes_namespace_v1" "app" {
      metadata {
        name = component.input.namespace.value
      }
    }

    resource "kubernetes_service_account_v1" "app" {
      metadata {
        name      = component.input.service_account.value
        namespace = kubernetes_namespace_v1.app.metadata[0].name
      }
    }

    # No password anywhere: each loop mints a 15-minute token signed with the
    # Pod Identity credentials and uses it as the PostgreSQL password.
    resource "kubernetes_deployment_v1" "app" {
      metadata {
        name      = component.input.name.value
        namespace = kubernetes_namespace_v1.app.metadata[0].name
        labels    = { app = component.input.name.value }
      }
      spec {
        replicas = component.input.replicas.value
        selector {
          match_labels = { app = component.input.name.value }
        }
        template {
          metadata {
            labels = { app = component.input.name.value }
          }
          spec {
            service_account_name = kubernetes_service_account_v1.app.metadata[0].name
            container {
              name    = "app"
              image   = component.input.image.value
              command = ["/bin/sh", "-ec"]
              args = [<<-EOT
                apk add --no-cache aws-cli >/dev/null
                while true; do
                  export PGPASSWORD=$(aws rds generate-db-auth-token --hostname "$PGHOST" --port "$PGPORT" --username "$PGUSER" --region "$AWS_REGION")
                  psql -v ON_ERROR_STOP=1 -qAt \
                    -c "CREATE TABLE IF NOT EXISTS heartbeats (pod text, at timestamptz DEFAULT now())" \
                    -c "INSERT INTO heartbeats (pod) VALUES ('$HOSTNAME')" \
                    -c "SELECT 'connected as ' || current_user || ', heartbeats=' || count(*) FROM heartbeats"
                  sleep 30
                done
                EOT
              ]
              env {
                name  = "AWS_REGION"
                value = component.input.region.value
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
                name  = "PGUSER"
                value = component.input.db_user.value
              }
              env {
                name  = "PGSSLMODE"
                value = "require"
              }
            }
          }
        }
      }
      depends_on = tm_hcl_expression("[${tm_join(", ", component.input.depends_on.value)}]")
    }
  }
}
