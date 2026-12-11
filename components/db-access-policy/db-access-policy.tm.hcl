generate_hcl "_tmgen-db-access-policy.tf" {
  lets {
    a = component.input.account.value
  }
  content {
    resource "aws_iam_role_policy" "db_access" {
      role = aws_iam_role.pod.id
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = [
          {
            Sid      = "FindInstance"
            Effect   = "Allow"
            Action   = "rds:DescribeDBInstances"
            Resource = "arn:aws:rds:${let.a.region}:${let.a.account_id}:db:${component.input.db_identifier.value}"
          },
          {
            Sid      = "LoginAsUser"
            Effect   = "Allow"
            Action   = "rds-db:connect"
            Resource = "arn:aws:rds-db:${let.a.region}:${let.a.account_id}:dbuser:${var.db_resource_id}/${component.input.db_user.value}"
          },
        ]
      })
    }
  }
}
