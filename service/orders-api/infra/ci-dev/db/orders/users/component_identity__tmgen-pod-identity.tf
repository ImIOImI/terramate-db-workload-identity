// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_iam_user" "pod_shim" {
  name = "tmdb-ci-dev-orders-db-admin-podid-shim"
}
resource "aws_iam_access_key" "pod_shim" {
  user = aws_iam_user.pod_shim.name
}
resource "aws_iam_role" "pod" {
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "pods.eks.amazonaws.com"
        }
        Action = [
          "sts:AssumeRole",
          "sts:TagSession",
        ]
      },
      {
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_user.pod_shim.arn
        }
        Action = "sts:AssumeRole"
      },
    ]
  })
  name                 = "tmdb-ci-dev-orders-db-admin"
  permissions_boundary = "arn:aws:iam::000000000098:policy/tmdb-db-admin-boundary"
}
resource "aws_iam_user_policy" "pod_shim" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = aws_iam_role.pod.arn
      },
    ]
  })
  user = aws_iam_user.pod_shim.name
}
resource "kubernetes_secret_v1" "pod_aws_config" {
  data = {
    config = <<-EOT
[default]
region = us-east-1
role_arn = ${aws_iam_role.pod.arn}
source_profile = shim

[profile shim]
aws_access_key_id = ${aws_iam_access_key.pod_shim.id}
aws_secret_access_key = ${aws_iam_access_key.pod_shim.secret}
EOT

  }
  depends_on = [
    kubernetes_namespace_v1.db_admin,
    aws_iam_user_policy.pod_shim,
  ]
  metadata {
    name      = "db-admin-aws-config"
    namespace = "tmdb-ci-dev-orders-db-admin"
  }
}
locals {
  pod_identity_ready = kubernetes_secret_v1.pod_aws_config.id
}
