generate_hcl "_tmgen-orders-api-app.tf" {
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
            annotations = {
              "tmdb.io/pod-identity" = local.pod_identity_ready
            }
          }
          spec {
            service_account_name = kubernetes_service_account_v1.app.metadata[0].name
            container {
              name              = "app"
              image             = component.input.image.value
              image_pull_policy = component.input.image_pull_policy.value
              port {
                name           = "http"
                container_port = 8080
              }
              tm_dynamic "env" {
                for_each = {
                  AWS_REGION = component.input.region.value
                  PGHOST     = tm_hcl_expression("var.db_address")
                  PGPORT     = tm_hcl_expression("tostring(var.db_port)")
                  PGDATABASE = tm_hcl_expression("var.db_name")
                  PGUSER     = component.input.db_user.value
                  PGSSLMODE  = "require"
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
              readiness_probe {
                http_get {
                  path = "/healthz"
                  port = "http"
                }
                period_seconds = 5
              }
              liveness_probe {
                http_get {
                  path = "/healthz"
                  port = "http"
                }
                initial_delay_seconds = 10
                period_seconds        = 20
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
                  secret_name = "${component.input.service_account.value}-aws-config"
                }
              }
            }
          }
        }
      }
    }

    resource "kubernetes_service_v1" "app" {
      metadata {
        name      = component.input.name.value
        namespace = kubernetes_namespace_v1.app.metadata[0].name
      }
      spec {
        selector = { app = component.input.name.value }
        port {
          name        = "http"
          port        = 80
          target_port = "http"
        }
      }
    }
  }
}
