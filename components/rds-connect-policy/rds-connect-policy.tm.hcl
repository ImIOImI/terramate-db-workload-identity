generate_hcl "_tmgen-rds-connect-policy.tf" {
  content {
    resource "aws_iam_role_policy" "rds_connect" {
      role = aws_iam_role.pod.id
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect   = "Allow"
          Action   = "rds-db:connect"
          Resource = "arn:aws:rds-db:${component.input.region.value}:${component.input.account_id.value}:dbuser:${var.db_resource_id}/${component.input.db_user.value}"
        }]
      })
    }
  }
}
