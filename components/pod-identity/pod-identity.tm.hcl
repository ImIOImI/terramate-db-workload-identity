generate_hcl "_tmgen-pod-identity.tf" {
  condition = component.input.account.value.endpoint == ""
  content {
    resource "aws_iam_role" "pod" {
      name                 = component.input.role_name.value
      permissions_boundary = component.input.permissions_boundary.value
      assume_role_policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect    = "Allow"
          Principal = { Service = "pods.eks.amazonaws.com" }
          Action    = ["sts:AssumeRole", "sts:TagSession"]
          # Session tags Pod Identity sets: only this cluster/namespace/ServiceAccount may use the role.
          Condition = { StringEquals = {
            "aws:SourceAccount"                         = component.input.account.value.account_id
            "aws:RequestTag/eks-cluster-name"           = component.input.account.value.cluster_name
            "aws:RequestTag/kubernetes-namespace"       = component.input.namespace.value
            "aws:RequestTag/kubernetes-service-account" = component.input.service_account.value
          } }
        }]
      })
    }

    resource "aws_eks_pod_identity_association" "pod" {
      cluster_name    = component.input.account.value.cluster_name
      namespace       = component.input.namespace.value
      service_account = component.input.service_account.value
      role_arn        = aws_iam_role.pod.arn
    }

    locals {
      pod_identity_ready = aws_eks_pod_identity_association.pod.id
    }
  }
}

# MiniStack records Pod Identity associations but never hands pods
# credentials. Stand-in: an IAM user whose only right is assuming the same
# role, written into an AWS config file the pod mounts. The pod still acts as
# the role, so the role's policies are what MiniStack (AUTH=true) evaluates.
generate_hcl "_tmgen-pod-identity.tf" {
  condition = component.input.account.value.endpoint != ""
  content {
    resource "aws_iam_user" "pod_shim" {
      name = "${component.input.role_name.value}-podid-shim"
    }

    resource "aws_iam_access_key" "pod_shim" {
      user = aws_iam_user.pod_shim.name
    }

    resource "aws_iam_role" "pod" {
      name                 = component.input.role_name.value
      permissions_boundary = component.input.permissions_boundary.value
      assume_role_policy = jsonencode({
        Version = "2012-10-17"
        Statement = [
          {
            Effect    = "Allow"
            Principal = { Service = "pods.eks.amazonaws.com" }
            Action    = ["sts:AssumeRole", "sts:TagSession"]
          },
          {
            Effect    = "Allow"
            Principal = { AWS = aws_iam_user.pod_shim.arn }
            Action    = "sts:AssumeRole"
          },
        ]
      })
    }

    resource "aws_iam_user_policy" "pod_shim" {
      user = aws_iam_user.pod_shim.name
      policy = jsonencode({
        Version   = "2012-10-17"
        Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Resource = aws_iam_role.pod.arn }]
      })
    }

    resource "kubernetes_secret_v1" "pod_aws_config" {
      metadata {
        name      = "${component.input.service_account.value}-aws-config"
        namespace = component.input.namespace.value
      }
      data = {
        config = <<-CFG
          [default]
          region = ${component.input.account.value.region}
          role_arn = ${aws_iam_role.pod.arn}
          source_profile = shim

          [profile shim]
          aws_access_key_id = ${aws_iam_access_key.pod_shim.id}
          aws_secret_access_key = ${aws_iam_access_key.pod_shim.secret}
        CFG
      }
      depends_on = tm_hcl_expression("[${component.input.namespace_resource.value}, aws_iam_user_policy.pod_shim]")
    }

    locals {
      pod_identity_ready = kubernetes_secret_v1.pod_aws_config.id
    }
  }
}
