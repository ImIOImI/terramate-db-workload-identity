generate_hcl "_tmgen-service-namespace.tf" {
  content {
    resource "kubernetes_namespace_v1" "service" {
      metadata {
        name = component.input.name.value
      }
      depends_on = tm_hcl_expression("[${tm_join(", ", component.input.depends_on.value)}]")
    }
  }
}
