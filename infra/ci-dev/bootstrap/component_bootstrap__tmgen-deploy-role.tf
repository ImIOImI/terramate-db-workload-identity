// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

resource "aws_iam_role" "deploy" {
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::000000000098:root"
        }
        Action = "sts:AssumeRole"
      },
    ]
  })
  name = "tmdb-deploy"
}
resource "aws_iam_role_policy" "deploy" {
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
        ]
        Effect = "Allow"
        Resource = [
          "arn:aws:s3:::tmdb-state-ci-dev-000000000098",
          "arn:aws:s3:::tmdb-state-ci-dev-000000000098/*",
        ]
        Sid = "State"
      },
      {
        Action   = "eks:DescribeCluster"
        Effect   = "Allow"
        Resource = "arn:aws:eks:us-east-1:000000000098:cluster/tmhs-eks-ci-dev"
        Sid      = "ReadCluster"
      },
      {
        Action = [
          "eks:CreatePodIdentityAssociation",
          "eks:DescribePodIdentityAssociation",
          "eks:UpdatePodIdentityAssociation",
          "eks:DeletePodIdentityAssociation",
          "eks:ListPodIdentityAssociations",
          "eks:TagResource",
        ]
        Effect = "Allow"
        Resource = [
          "arn:aws:eks:us-east-1:000000000098:cluster/tmhs-eks-ci-dev",
          "arn:aws:eks:us-east-1:000000000098:podidentityassociation/tmhs-eks-ci-dev/*",
        ]
        Sid = "PodIdentity"
      },
      {
        Action = [
          "iam:GetRole",
          "iam:DeleteRole",
          "iam:TagRole",
          "iam:UntagRole",
          "iam:UpdateAssumeRolePolicy",
          "iam:PutRolePolicy",
          "iam:GetRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "iam:ListInstanceProfilesForRole",
        ]
        Effect   = "Allow"
        Resource = "arn:aws:iam::000000000098:role/tmdb-ci-dev-*"
        Sid      = "PodRoles"
      },
      {
        Action = "iam:CreateRole"
        Condition = {
          StringEquals = {
            "iam:PermissionsBoundary" = "arn:aws:iam::000000000098:policy/tmdb-pod-boundary"
          }
        }
        Effect   = "Allow"
        Resource = "arn:aws:iam::000000000098:role/tmdb-ci-dev-*"
        Sid      = "CreatePodRolesOnlyWithBoundary"
      },
      {
        Action = "iam:PassRole"
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "pods.eks.amazonaws.com"
          }
        }
        Effect   = "Allow"
        Resource = "arn:aws:iam::000000000098:role/tmdb-ci-dev-*"
        Sid      = "PassPodRolesToEks"
      },
      {
        Action = [
          "s3:*",
          "dynamodb:*",
        ]
        Effect = "Deny"
        Resource = [
          "arn:aws:s3:::tmhs-state-*",
          "arn:aws:s3:::tmhs-state-*/*",
          "arn:aws:dynamodb:*:*:table/tmhs-*",
        ]
        Sid = "DenyPlatformState"
      },
      {
        Action = [
          "sts:AssumeRole",
          "sts:TagSession",
          "iam:PassRole",
        ]
        Effect   = "Deny"
        Resource = "arn:aws:iam::*:role/tmhs-*"
        Sid      = "DenyPlatformRoles"
      },
      {
        Action = [
          "iam:DeleteRolePermissionsBoundary",
          "iam:PutRolePermissionsBoundary",
          "iam:CreatePolicyVersion",
          "iam:DeletePolicy",
          "iam:SetDefaultPolicyVersion",
        ]
        Effect   = "Deny"
        Resource = "*"
        Sid      = "KeepBoundary"
      },
      {
        Action = [
          "ec2:Describe*",
          "ec2:CreateSecurityGroup",
          "ec2:DeleteSecurityGroup",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:CreateTags",
          "ec2:DeleteTags",
        ]
        Effect   = "Allow"
        Resource = "*"
        Sid      = "Network"
      },
      {
        Action = "rds:*"
        Effect = "Allow"
        Resource = [
          "arn:aws:rds:us-east-1:000000000098:db:tmdb-ci-dev-*",
          "arn:aws:rds:us-east-1:000000000098:subgrp:tmdb-ci-dev-*",
          "arn:aws:rds:us-east-1:000000000098:snapshot:tmdb-ci-dev-*",
          "arn:aws:rds:us-east-1:000000000098:pg:default*",
          "arn:aws:rds:us-east-1:000000000098:og:default*",
        ]
        Sid = "Rds"
      },
      {
        Action = [
          "rds:Describe*",
          "rds:ListTagsForResource",
        ]
        Effect   = "Allow"
        Resource = "*"
        Sid      = "RdsRead"
      },
      {
        Action = "iam:CreateServiceLinkedRole"
        Condition = {
          StringEquals = {
            "iam:AWSServiceName" = "rds.amazonaws.com"
          }
        }
        Effect   = "Allow"
        Resource = "*"
        Sid      = "RdsServiceLinkedRole"
      },
      {
        Action = "secretsmanager:*"
        Effect = "Allow"
        Resource = [
          "arn:aws:secretsmanager:us-east-1:000000000098:secret:rds!db-*",
          "arn:aws:secretsmanager:us-east-1:000000000098:secret:tmdb-ci-dev-*",
        ]
        Sid = "MasterSecret"
      },
      {
        Action = [
          "secretsmanager:GetRandomPassword",
          "kms:DescribeKey",
        ]
        Effect   = "Allow"
        Resource = "*"
        Sid      = "MasterSecretSupport"
      },
      {
        Action = [
          "rds:CreateDBSubnetGroup",
          "rds:ModifyDBSubnetGroup",
          "rds:DeleteDBSubnetGroup",
          "rds:AddTagsToResource",
          "rds:RemoveTagsFromResource",
        ]
        Effect   = "Allow"
        Resource = "*"
        Sid      = "MiniStackRdsUnscopedCalls"
      },
      {
        Action = [
          "iam:CreateUser",
          "iam:DeleteUser",
          "iam:GetUser",
          "iam:TagUser",
          "iam:ListGroupsForUser",
          "iam:PutUserPolicy",
          "iam:GetUserPolicy",
          "iam:DeleteUserPolicy",
          "iam:ListUserPolicies",
          "iam:ListAttachedUserPolicies",
          "iam:CreateAccessKey",
          "iam:DeleteAccessKey",
          "iam:ListAccessKeys",
        ]
        Effect   = "Allow"
        Resource = "arn:aws:iam::000000000098:user/tmdb-ci-dev-*"
        Sid      = "PodIdentityShimUsers"
      },
    ]
  })
  role = aws_iam_role.deploy.id
}
resource "aws_iam_policy" "pod_boundary" {
  name = "tmdb-pod-boundary"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadRdsMasterSecrets"
        Effect = "Allow"
        Action = "secretsmanager:GetSecretValue"
        Resource = [
          "arn:aws:secretsmanager:us-east-1:000000000098:secret:rds!db-*",
          "arn:aws:secretsmanager:us-east-1:000000000098:secret:tmdb-ci-dev-*",
        ]
      },
      {
        Sid      = "FindRdsInstances"
        Effect   = "Allow"
        Action   = "rds:DescribeDBInstances"
        Resource = "arn:aws:rds:us-east-1:000000000098:db:tmdb-ci-dev-*"
      },
      {
        Sid      = "ConnectToRds"
        Effect   = "Allow"
        Action   = "rds-db:connect"
        Resource = "arn:aws:rds-db:us-east-1:000000000098:dbuser:*/*"
      },
    ]
  })
}
resource "aws_iam_policy" "developer" {
  description = "Assume tmdb-deploy: this project's state and resources in ci-dev, nothing of tmhs"
  name        = "tmdb-developer"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = aws_iam_role.deploy.arn
      },
    ]
  })
}
resource "aws_eks_access_entry" "deploy" {
  cluster_name  = "tmhs-eks-ci-dev"
  principal_arn = aws_iam_role.deploy.arn
  type          = "STANDARD"
}
resource "aws_eks_access_policy_association" "deploy" {
  cluster_name  = "tmhs-eks-ci-dev"
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  principal_arn = aws_eks_access_entry.deploy.principal_arn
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
