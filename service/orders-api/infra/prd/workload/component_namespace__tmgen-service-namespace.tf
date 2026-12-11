// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "kubernetes_namespace_v1" "service" {
  depends_on = [
    aws_eks_pod_identity_association.pod,
  ]
  metadata {
    name = "orders-api"
  }
}
