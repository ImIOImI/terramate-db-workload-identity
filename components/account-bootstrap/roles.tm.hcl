# tmdb-deploy is the only identity the db and workload stacks run as. Its
# policy is the project's blast radius in this account:
#   - state: this project's bucket only; hubspoke's state, locks and roles
#     are explicitly denied, so no later grant can reopen them
#   - names: RDS, IAM, secrets and SGs under tmdb-<env>-*
#   - pod roles: creatable only with tmdb-pod-boundary (services: find tmdb
#     RDS instances, rds-db:connect) or tmdb-db-admin-boundary (read tmdb RDS
#     master secrets) attached; boundaries cannot be removed or edited, and
#     this role cannot assume the pod roles it creates
generate_hcl "_tmgen-deploy-role.tf" {
  lets {
    acct    = component.input.account.value.account_id
    region  = component.input.account.value.region
    p       = component.input.prefix.value
    env     = component.input.env.value
    named   = "${component.input.prefix.value}-${component.input.env.value}-*"
    bucket  = "arn:aws:s3:::${component.input.account.value.state_bucket}"
    cluster = "arn:aws:eks:${component.input.account.value.region}:${component.input.account.value.account_id}:cluster/${component.input.account.value.cluster_name}"
    local   = component.input.account.value.endpoint != ""
    hs      = component.input.platform_prefix.value
    project = component.input.project.value
    # Value RDS tags its managed master secrets with (aws:rds:primaryDBInstanceArn).
    db_arns = "arn:aws:rds:${component.input.account.value.region}:${component.input.account.value.account_id}:db:${component.input.prefix.value}-${component.input.env.value}-*"
  }
  content {
    resource "aws_iam_role" "deploy" {
      name = "${let.p}-deploy"
      assume_role_policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect = "Allow"
          # The account root delegates to IAM: whoever holds tmdb-developer
          # (or admin rights) in this account may assume it.
          Principal = { AWS = "arn:aws:iam::${let.acct}:root" }
          Action    = "sts:AssumeRole"
        }]
      })
    }

    resource "aws_iam_role_policy" "deploy" {
      role = aws_iam_role.deploy.id
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = tm_concat([
          {
            Sid      = "State"
            Effect   = "Allow"
            Action   = ["s3:ListBucket", "s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
            Resource = [let.bucket, "${let.bucket}/*"]
          },
          {
            Sid      = "ReadCluster"
            Effect   = "Allow"
            Action   = "eks:DescribeCluster"
            Resource = let.cluster
          },
          {
            Sid      = "PodIdentityRead"
            Effect   = "Allow"
            Action   = ["eks:DescribePodIdentityAssociation", "eks:ListPodIdentityAssociations", "eks:ListTagsForResource"]
            Resource = [let.cluster, "arn:aws:eks:${let.region}:${let.acct}:podidentityassociation/${component.input.account.value.cluster_name}/*"]
          },
          {
            Sid       = "PodIdentityCreateOwn"
            Effect    = "Allow"
            Action    = ["eks:CreatePodIdentityAssociation", "eks:TagResource"]
            Resource  = [let.cluster, "arn:aws:eks:${let.region}:${let.acct}:podidentityassociation/${component.input.account.value.cluster_name}/*"]
            Condition = { StringEquals = { "aws:RequestTag/Project" = let.project } }
          },
          {
            Sid       = "PodIdentityChangeOwn"
            Effect    = "Allow"
            Action    = ["eks:UpdatePodIdentityAssociation", "eks:DeletePodIdentityAssociation", "eks:UntagResource"]
            Resource  = "arn:aws:eks:${let.region}:${let.acct}:podidentityassociation/${component.input.account.value.cluster_name}/*"
            Condition = { StringEquals = { "aws:ResourceTag/Project" = let.project } }
          },
          {
            Sid       = "PodIdentityKeepOthersTags"
            Effect    = "Deny"
            Action    = "eks:TagResource"
            Resource  = "arn:aws:eks:${let.region}:${let.acct}:podidentityassociation/*"
            Condition = { StringNotEquals = { "aws:ResourceTag/Project" = let.project }, Null = { "aws:ResourceTag/Project" = "false" } }
          },
          {
            Sid    = "PodRoles"
            Effect = "Allow"
            Action = [
              "iam:GetRole", "iam:DeleteRole", "iam:TagRole", "iam:UntagRole", "iam:UpdateAssumeRolePolicy",
              "iam:PutRolePolicy", "iam:GetRolePolicy", "iam:DeleteRolePolicy", "iam:ListRolePolicies",
              "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole",
            ]
            Resource = "arn:aws:iam::${let.acct}:role/${let.named}"
          },
          {
            Sid      = "CreatePodRolesOnlyWithBoundary"
            Effect   = "Allow"
            Action   = "iam:CreateRole"
            Resource = "arn:aws:iam::${let.acct}:role/${let.named}"
            Condition = { StringEquals = { "iam:PermissionsBoundary" = [
              "arn:aws:iam::${let.acct}:policy/${let.p}-pod-boundary",
              "arn:aws:iam::${let.acct}:policy/${let.p}-db-admin-boundary",
            ] } }
          },
          {
            Sid       = "PassPodRolesToEks"
            Effect    = "Allow"
            Action    = "iam:PassRole"
            Resource  = "arn:aws:iam::${let.acct}:role/${let.named}"
            Condition = { StringEquals = { "iam:PassedToService" = "pods.eks.amazonaws.com" } }
          },
          {
            Sid      = "DenyPlatformState"
            Effect   = "Deny"
            Action   = ["s3:*", "dynamodb:*"]
            Resource = ["arn:aws:s3:::${let.hs}-state-*", "arn:aws:s3:::${let.hs}-state-*/*", "arn:aws:dynamodb:*:*:table/${let.hs}-*"]
          },
          {
            Sid      = "DenyPlatformRoles"
            Effect   = "Deny"
            Action   = ["sts:AssumeRole", "sts:TagSession", "iam:PassRole"]
            Resource = "arn:aws:iam::*:role/${let.hs}-*"
          },
          {
            Sid      = "DenyAssumingPodRoles"
            Effect   = "Deny"
            Action   = ["sts:AssumeRole", "sts:TagSession"]
            Resource = "arn:aws:iam::${let.acct}:role/${let.named}"
          },
          {
            Sid      = "KeepBoundary"
            Effect   = "Deny"
            Action   = ["iam:DeleteRolePermissionsBoundary", "iam:PutRolePermissionsBoundary", "iam:CreatePolicyVersion", "iam:DeletePolicy", "iam:SetDefaultPolicyVersion"]
            Resource = "*"
          },
          {
            Sid      = "Network"
            Effect   = "Allow"
            Action   = ["ec2:Describe*", "ec2:CreateSecurityGroup", "ec2:DeleteSecurityGroup", "ec2:AuthorizeSecurityGroupIngress", "ec2:AuthorizeSecurityGroupEgress", "ec2:RevokeSecurityGroupIngress", "ec2:RevokeSecurityGroupEgress", "ec2:CreateTags", "ec2:DeleteTags"]
            Resource = "*"
          },
          {
            Sid    = "Rds"
            Effect = "Allow"
            Action = "rds:*"
            Resource = [
              "arn:aws:rds:${let.region}:${let.acct}:db:${let.named}",
              "arn:aws:rds:${let.region}:${let.acct}:subgrp:${let.named}",
              "arn:aws:rds:${let.region}:${let.acct}:snapshot:${let.named}",
              "arn:aws:rds:${let.region}:${let.acct}:pg:default*",
              "arn:aws:rds:${let.region}:${let.acct}:og:default*",
            ]
          },
          {
            Sid      = "RdsRead"
            Effect   = "Allow"
            Action   = ["rds:Describe*", "rds:ListTagsForResource"]
            Resource = "*"
          },
          {
            Sid       = "RdsServiceLinkedRole"
            Effect    = "Allow"
            Action    = "iam:CreateServiceLinkedRole"
            Resource  = "*"
            Condition = { StringEquals = { "iam:AWSServiceName" = "rds.amazonaws.com" } }
          },
          {
            Sid    = "MasterSecret"
            Effect = "Allow"
            Action = "secretsmanager:*"
            Resource = [
              "arn:aws:secretsmanager:${let.region}:${let.acct}:secret:rds!db-*",
              "arn:aws:secretsmanager:${let.region}:${let.acct}:secret:${let.named}",
            ]
          },
          {
            Sid    = "DenyOtherRdsMasterSecrets"
            Effect = "Deny"
            Action = [
              "secretsmanager:GetSecretValue", "secretsmanager:PutSecretValue", "secretsmanager:UpdateSecret",
              "secretsmanager:UpdateSecretVersionStage", "secretsmanager:DeleteSecret", "secretsmanager:RestoreSecret",
              "secretsmanager:RotateSecret", "secretsmanager:CancelRotateSecret", "secretsmanager:PutResourcePolicy",
              "secretsmanager:DeleteResourcePolicy", "secretsmanager:UntagResource",
            ]
            Resource  = "arn:aws:secretsmanager:${let.region}:${let.acct}:secret:rds!db-*"
            Condition = { StringNotLike = { "aws:ResourceTag/aws:rds:primaryDBInstanceArn" = let.db_arns } }
          },
          {
            Sid      = "MasterSecretSupport"
            Effect   = "Allow"
            Action   = ["secretsmanager:GetRandomPassword", "kms:DescribeKey"]
            Resource = "*"
          },
          ],
          # MiniStack only. It authorizes RDS calls that name no DB instance or
          # cluster (subnet groups, tagging) against "*" rather than their own
          # ARN, so the scoped Rds statement above cannot match them there.
          let.local ? [{
            Sid      = "MiniStackRdsUnscopedCalls"
            Effect   = "Allow"
            Action   = ["rds:CreateDBSubnetGroup", "rds:ModifyDBSubnetGroup", "rds:DeleteDBSubnetGroup", "rds:AddTagsToResource", "rds:RemoveTagsFromResource"]
            Resource = "*"
          }] : [],
          # MiniStack only: the pod-identity credentials shim is an IAM user.
          let.local ? [{
            Sid    = "PodIdentityShimUsers"
            Effect = "Allow"
            Action = [
              "iam:CreateUser", "iam:DeleteUser", "iam:GetUser", "iam:TagUser", "iam:ListGroupsForUser",
              "iam:PutUserPolicy", "iam:GetUserPolicy", "iam:DeleteUserPolicy", "iam:ListUserPolicies",
              "iam:ListAttachedUserPolicies", "iam:CreateAccessKey", "iam:DeleteAccessKey", "iam:ListAccessKeys",
            ]
            Resource = "arn:aws:iam::${let.acct}:user/${let.named}"
          }] : [],
        )
      })
    }

    resource "aws_iam_policy" "pod_boundary" {
      name = "${let.p}-pod-boundary"
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = [
          {
            Sid      = "FindRdsInstances"
            Effect   = "Allow"
            Action   = "rds:DescribeDBInstances"
            Resource = "arn:aws:rds:${let.region}:${let.acct}:db:${let.named}"
          },
          {
            Sid      = "ConnectToRds"
            Effect   = "Allow"
            Action   = "rds-db:connect"
            Resource = "arn:aws:rds-db:${let.region}:${let.acct}:dbuser:*/*"
          },
        ]
      })
    }

    resource "aws_iam_policy" "db_admin_boundary" {
      name = "${let.p}-db-admin-boundary"
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = [
          {
            Sid       = "ReadRdsManagedMasterSecrets"
            Effect    = "Allow"
            Action    = "secretsmanager:GetSecretValue"
            Resource  = "arn:aws:secretsmanager:${let.region}:${let.acct}:secret:rds!db-*"
            Condition = { StringLike = { "aws:ResourceTag/aws:rds:primaryDBInstanceArn" = let.db_arns } }
          },
          {
            Sid      = "ReadProjectSecrets"
            Effect   = "Allow"
            Action   = "secretsmanager:GetSecretValue"
            Resource = "arn:aws:secretsmanager:${let.region}:${let.acct}:secret:${let.named}"
          },
        ]
      })
    }

    # Attach to the people (group, SSO permission set) who work on this project
    # in this account: it grants exactly "become tmdb-deploy".
    resource "aws_iam_policy" "developer" {
      name        = "${let.p}-developer"
      description = "Assume ${let.p}-deploy: this project's state and resources in ${let.env}, nothing of ${let.hs}"
      policy = jsonencode({
        Version   = "2012-10-17"
        Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Resource = aws_iam_role.deploy.arn }]
      })
    }

    # Its own access entry, not hubspoke's. Cluster admin because the stacks
    # create namespaces; see README "Production deltas".
    resource "aws_eks_access_entry" "deploy" {
      cluster_name  = component.input.account.value.cluster_name
      principal_arn = aws_iam_role.deploy.arn
      type          = "STANDARD"
    }

    resource "aws_eks_access_policy_association" "deploy" {
      cluster_name  = component.input.account.value.cluster_name
      principal_arn = aws_eks_access_entry.deploy.principal_arn
      policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
      access_scope {
        type = "cluster"
      }
    }

    output "deploy_role_arn" {
      value = aws_iam_role.deploy.arn
    }

    output "developer_policy_arn" {
      value = aws_iam_policy.developer.arn
    }
  }
}
