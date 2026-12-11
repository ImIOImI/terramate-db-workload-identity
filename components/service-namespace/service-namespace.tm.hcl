generate_hcl "_tmgen-service-namespace.tf" {
  content {
    resource "kubernetes_namespace_v1" "service" {
      metadata {
        name = component.input.name.value
      }
    }
  }
}
