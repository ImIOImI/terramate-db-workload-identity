define "component" "metadata" {
  class       = "components/orders-api-app"
  version     = "0.2.0"
  name        = "orders-api-app"
  description = "Namespace, ServiceAccount, Deployment + Service for app/ (orders-api), which logs into PostgreSQL with RDS IAM auth tokens"
}

# Needs var.db_* (db-connection component) and local.pod_identity_ready
# (pod-identity component) in the same stack.
define "component" {
  input "name" {
    type        = string
    description = "app name (Deployment, Service, labels)"
  }
  input "namespace" {
    type        = string
    description = "namespace to create"
  }
  input "service_account" {
    type        = string
    description = "ServiceAccount to create"
  }
  input "region" {
    type        = string
    description = "AWS region, for token signing"
  }
  input "db_user" {
    type        = string
    description = "PostgreSQL role to log in as"
  }
  input "image" {
    type        = string
    description = "orders-api image"
  }
  input "image_pull_policy" {
    type        = string
    description = "Never for images imported straight into a local k3s"
    default     = "IfNotPresent"
  }
  input "replicas" {
    type        = number
    description = "Deployment replicas"
    default     = 1
  }
  input "local_aws_config" {
    type        = bool
    description = "MiniStack env: mount the pod-identity shim's AWS config and point the SDK at MiniStack"
    default     = false
  }
}
