// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "kubernetes_namespace_v1" "service" {
  depends_on = [
  ]
  metadata {
    name = "orders-api"
  }
}
