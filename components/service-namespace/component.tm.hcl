define "component" "metadata" {
  class       = "components/service-namespace"
  version     = "0.1.0"
  name        = "service-namespace"
  description = "The service's namespace, as kubernetes_namespace_v1.service; ArgoCD deploys into it"
}

define "component" {
  input "name" {
    type        = string
    description = "namespace name"
  }
  input "depends_on" {
    type        = any
    description = "resource addresses the namespace waits for; pods admitted before their Pod Identity association exists never get credentials"
    default     = []
  }
}
