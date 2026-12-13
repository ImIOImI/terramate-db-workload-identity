// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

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
        Condition = {
          StringEquals = {
            "aws:SourceAccount"                         = "333333333333"
            "aws:RequestTag/eks-cluster-name"           = "tmhs-eks-prd"
            "aws:RequestTag/kubernetes-namespace"       = "tmdb-prd-orders-db-admin"
            "aws:RequestTag/kubernetes-service-account" = "db-admin"
          }
        }
      },
    ]
  })
  name                 = "tmdb-prd-orders-db-admin"
  permissions_boundary = "arn:aws:iam::333333333333:policy/tmdb-db-admin-boundary"
}
resource "aws_eks_pod_identity_association" "pod" {
  cluster_name    = "tmhs-eks-prd"
  namespace       = "tmdb-prd-orders-db-admin"
  role_arn        = aws_iam_role.pod.arn
  service_account = "db-admin"
}
locals {
  pod_identity_ready = aws_eks_pod_identity_association.pod.id
}
