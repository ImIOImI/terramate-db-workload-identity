mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::000000000098:role/tmdb-deploy" }
  }
  mock_resource "aws_iam_policy" {
    defaults = { arn = "arn:aws:iam::000000000098:policy/mock" }
  }
}

run "rds_master_secrets_limited_to_this_project" {
  command = plan

  assert {
    condition = anytrue([for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      s.Effect == "Deny"
      && contains(flatten([s.Action]), "secretsmanager:GetSecretValue")
      && contains(flatten([s.Resource]), "arn:aws:secretsmanager:us-east-1:000000000098:secret:rds!db-*")
      && try(s.Condition.StringNotLike["aws:ResourceTag/aws:rds:primaryDBInstanceArn"], "") == "arn:aws:rds:us-east-1:000000000098:db:tmdb-ci-dev-*"
    ])
    error_message = "tmdb-deploy must be denied other projects' RDS-managed master secrets"
  }

  assert {
    condition = alltrue([for s in jsondecode(aws_iam_policy.db_admin_boundary.policy).Statement :
      try(s.Condition.StringLike["aws:ResourceTag/aws:rds:primaryDBInstanceArn"], "") == "arn:aws:rds:us-east-1:000000000098:db:tmdb-ci-dev-*"
      if contains(flatten([s.Resource]), "arn:aws:secretsmanager:us-east-1:000000000098:secret:rds!db-*")
    ])
    error_message = "db-admin boundary may read only this project's RDS-managed master secrets"
  }
}

run "service_boundary_cannot_read_secrets" {
  command = plan

  assert {
    condition = !anytrue([for s in jsondecode(aws_iam_policy.pod_boundary.policy).Statement :
      anytrue([for a in flatten([s.Action]) : startswith(a, "secretsmanager:")])
    ])
    error_message = "service pod boundary must not allow Secrets Manager"
  }

  assert {
    condition = !anytrue([for s in jsondecode(aws_iam_policy.db_admin_boundary.policy).Statement :
      contains(flatten([s.Action]), "rds-db:connect")
    ])
    error_message = "db-admin boundary must not allow rds-db:connect"
  }

  assert {
    condition = anytrue([for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      s.Effect == "Allow" && contains(flatten([s.Action]), "iam:CreateRole")
      && length(setsubtract(
        ["arn:aws:iam::000000000098:policy/tmdb-pod-boundary", "arn:aws:iam::000000000098:policy/tmdb-db-admin-boundary"],
        flatten([try(s.Condition.StringEquals["iam:PermissionsBoundary"], [])])
      )) == 0
    ])
    error_message = "tmdb-deploy must be able to create roles with either boundary"
  }
}

run "pod_identity_associations_limited_to_this_project" {
  command = plan

  assert {
    condition = alltrue([for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      try(s.Condition.StringEquals["aws:RequestTag/Project"], "") == "terramate-db-workload-identity"
      if s.Effect == "Allow" && contains(flatten([s.Action]), "eks:CreatePodIdentityAssociation")
    ])
    error_message = "associations may be created only tagged Project=terramate-db-workload-identity"
  }

  assert {
    condition = alltrue([for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      try(s.Condition.StringEquals["aws:ResourceTag/Project"], "") == "terramate-db-workload-identity"
      if s.Effect == "Allow" && length(setintersection(flatten([s.Action]),
        ["eks:UpdatePodIdentityAssociation", "eks:DeletePodIdentityAssociation", "eks:UntagResource"])) > 0
    ])
    error_message = "only this project's associations may be updated, deleted or untagged"
  }

  assert {
    condition = anytrue([for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      s.Effect == "Deny" && contains(flatten([s.Action]), "eks:TagResource")
      && try(s.Condition.StringNotEquals["aws:ResourceTag/Project"], "") == "terramate-db-workload-identity"
    ])
    error_message = "another project's associations must not be re-tagged"
  }
}

run "deploy_cannot_assume_pod_roles" {
  command = plan

  assert {
    condition = anytrue([for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      s.Effect == "Deny" && contains(flatten([s.Action]), "sts:AssumeRole")
      && contains(flatten([s.Resource]), "arn:aws:iam::000000000098:role/tmdb-ci-dev-*")
    ])
    error_message = "tmdb-deploy must be denied assuming tmdb-<env>-* roles"
  }
}
