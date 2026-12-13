define "component" "metadata" {
  class       = "components/account-bootstrap"
  version     = "0.1.0"
  name        = "account-bootstrap"
  description = "This project's IAM + state in one account, separate from hubspoke's: state bucket, least-privilege tmdb-deploy role, pod-role permission boundary, EKS access entry"
}

define "component" {
  input "account" {
    type        = any
    description = "one entry of global.accounts"
  }
  input "env" {
    type        = string
    description = "environment id; tmdb-deploy may only touch tmdb-<env>-* names"
  }
  input "prefix" {
    type        = string
    description = "global.project_prefix"
  }
  input "platform_prefix" {
    type        = string
    description = "terramate-eks-hubspoke's prefix; its state, locks and roles are explicitly denied to tmdb-deploy"
  }
  input "project" {
    type        = string
    description = "Project tag value; Pod Identity associations are scoped by it"
  }
}
