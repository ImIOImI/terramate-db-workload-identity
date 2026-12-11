// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_iam_role_policy" "rds_connect" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "rds-db:connect"
        Resource = "arn:aws:rds-db:us-east-1:000000000098:dbuser:${var.db_resource_id}/orders_api"
      },
    ]
  })
  role = aws_iam_role.pod.id
}
