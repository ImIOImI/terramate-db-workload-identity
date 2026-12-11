# Requires var.db_resource_id from the db-connection component in the same stack.
generate_hcl "_tmgen-pod-identity-db-access.tf" {
  content {
    resource "aws_iam_role" "workload" {
      name = component.input.role_name.value
      assume_role_policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect    = "Allow"
          Principal = { Service = "pods.eks.amazonaws.com" }
          Action    = ["sts:AssumeRole", "sts:TagSession"]
          Condition = {
            StringEquals = { "aws:SourceAccount" = component.input.account_id.value }
          }
        }]
      })
    }

    resource "aws_iam_role_policy" "rds_connect" {
      role = aws_iam_role.workload.id
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect   = "Allow"
          Action   = "rds-db:connect"
          Resource = "arn:aws:rds-db:${component.input.region.value}:${component.input.account_id.value}:dbuser:${var.db_resource_id}/${component.input.db_user.value}"
        }]
      })
    }

    resource "aws_eks_pod_identity_association" "workload" {
      cluster_name    = component.input.cluster_name.value
      namespace       = component.input.namespace.value
      service_account = component.input.service_account.value
      role_arn        = aws_iam_role.workload.arn
    }
  }
}
