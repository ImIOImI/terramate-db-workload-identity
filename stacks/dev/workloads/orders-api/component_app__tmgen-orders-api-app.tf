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
        annotations = {
          "tmdb.io/pod-identity" = local.pod_identity_ready
        }
        labels = {
          app = "orders-api"
        }
      }
      spec {
        service_account_name = kubernetes_service_account_v1.app.metadata[0].name
        container {
          image             = "ghcr.io/imioimi/terramate-db-workload-identity/orders-api:0.1.0"
          image_pull_policy = "IfNotPresent"
          name              = "app"
          port {
            container_port = 8080
            name           = "http"
          }
          env {
            name  = "AWS_REGION"
            value = "us-east-1"
          }
          env {
            name  = "PGDATABASE"
            value = var.db_name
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
            name  = "PGSSLMODE"
            value = "require"
          }
          env {
            name  = "PGUSER"
            value = "orders_api"
          }
          readiness_probe {
            period_seconds = 5
            http_get {
              path = "/healthz"
              port = "http"
            }
          }
          liveness_probe {
            initial_delay_seconds = 10
            period_seconds        = 20
            http_get {
              path = "/healthz"
              port = "http"
            }
          }
        }
      }
    }
  }
}
resource "kubernetes_service_v1" "app" {
  metadata {
    name      = "orders-api"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }
  spec {
    selector = {
      app = "orders-api"
    }
    port {
      name        = "http"
      port        = 80
      target_port = "http"
    }
  }
}
