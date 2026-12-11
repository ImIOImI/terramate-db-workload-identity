// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_iam_role" "workload" {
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
            "aws:SourceAccount" = "222222222222"
          }
        }
      },
    ]
  })
  name = "tmdb-dev-orders-api"
}
resource "aws_iam_role_policy" "rds_connect" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "rds-db:connect"
        Resource = "arn:aws:rds-db:us-east-1:222222222222:dbuser:${var.db_resource_id}/orders_api"
      },
    ]
  })
  role = aws_iam_role.workload.id
}
resource "aws_eks_pod_identity_association" "workload" {
  cluster_name    = "tmhs-eks-dev"
  namespace       = "orders-api"
  role_arn        = aws_iam_role.workload.arn
  service_account = "orders-api"
}
