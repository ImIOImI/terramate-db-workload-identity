generate_file "overlay/kustomization.yaml" {
  lets {
    n = component.input.name.value
    container = tm_merge(
      {
        name = "app"
        envFrom = [
          { configMapRef = { name = "db-${component.input.database.value}" } },
          { configMapRef = { name = "${component.input.name.value}-identity" } },
        ]
      },
      [for _ in(component.input.local.value ? [1] : []) : {
        imagePullPolicy = "Never"
        env = [
          { name = "AWS_CONFIG_FILE", value = "/var/run/aws/config" },
          { name = "AWS_ENDPOINT_URL", value = global.ministack_in_cluster_endpoint },
          # The Go SDK's assume-role client ignores AWS_ENDPOINT_URL.
          { name = "AWS_ENDPOINT_URL_STS", value = global.ministack_in_cluster_endpoint },
        ]
        volumeMounts = [{ name = "aws-config", mountPath = "/var/run/aws", readOnly = true }]
      }]...
    )
    pod = tm_merge(
      { containers = [let.container] },
      [for _ in(component.input.local.value ? [1] : []) : {
        volumes = [{ name = "aws-config", secret = { secretName = "${component.input.name.value}-aws-config" } }]
      }]...
    )
  }
  content = tm_yamlencode({
    apiVersion = "kustomize.config.k8s.io/v1alpha1"
    kind       = "Component"
    images = [{
      name    = let.n
      newName = component.input.image.value
      newTag  = component.input.image_tag.value
    }]
    configMapGenerator = [{
      name     = "${let.n}-identity"
      literals = ["PGUSER=${component.input.db_user.value}"]
    }]
    patches = [{
      target = { kind = "Deployment", name = let.n }
      patch = tm_yamlencode({
        apiVersion = "apps/v1"
        kind       = "Deployment"
        metadata   = { name = let.n }
        spec       = { template = { spec = let.pod } }
      })
    }]
  })
}
