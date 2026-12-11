// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_iam_role_policy" "db_access" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "FindInstance"
        Effect   = "Allow"
        Action   = "rds:DescribeDBInstances"
        Resource = "arn:aws:rds:us-east-1:000000000098:db:tmdb-ci-dev-orders"
      },
      {
        Sid      = "LoginAsUser"
        Effect   = "Allow"
        Action   = "rds-db:connect"
        Resource = "arn:aws:rds-db:us-east-1:000000000098:dbuser:${var.db_resource_id}/orders_api"
      },
    ]
  })
  role = aws_iam_role.pod.id
}
