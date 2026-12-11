# Everything here is known at generate time, so the file is committed and
# ArgoCD reads it from git. The endpoint is not (RDS assigns it), so the app
# resolves it from DB_INSTANCE_ID.
generate_file "overlay/kustomization.yaml" {
  content = tm_yamlencode({
    apiVersion = "kustomize.config.k8s.io/v1alpha1"
    kind       = "Component"
    configMapGenerator = [{
      name = "db-${component.input.name.value}"
      literals = [
        "DB_INSTANCE_ID=${component.input.identifier.value}",
        "PGDATABASE=${component.input.name.value}",
        "PGSSLMODE=require",
        "AWS_REGION=${component.input.region.value}",
      ]
    }]
  })
}
