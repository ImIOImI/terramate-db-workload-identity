define "component" "metadata" {
  class       = "components/pod-identity"
  version     = "0.1.0"
  name        = "pod-identity"
  description = "IAM role aws_iam_role.pod bound to a ServiceAccount via EKS Pod Identity; on MiniStack, a credentials shim instead"
}

# One per stack. Other components attach policies to aws_iam_role.pod and put
# local.pod_identity_ready in their pod template annotations: pods admitted
# before the binding exists get no credentials. On local envs pods also mount
# the <service_account>-aws-config Secret (local_aws_config inputs).
define "component" {
  input "role_name" {
    type        = string
    description = "IAM role name"
  }
  input "permissions_boundary" {
    type        = string
    description = "policy ARN every pod role must carry (tmdb-deploy cannot create a role without it)"
  }
  input "account" {
    type        = any
    description = "one entry of global.accounts"
  }
  input "namespace" {
    type        = string
    description = "ServiceAccount namespace"
  }
  input "service_account" {
    type        = string
    description = "ServiceAccount name"
  }
  input "namespace_resource" {
    type        = string
    description = "address of the kubernetes_namespace_v1 that owns `namespace` (the local shim Secret waits for it)"
  }
}
