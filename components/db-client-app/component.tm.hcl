define "component" "metadata" {
  class       = "components/db-client-app"
  version     = "0.1.0"
  name        = "db-client-app"
  description = "Namespace + ServiceAccount + Deployment that logs into PostgreSQL with a short-lived IAM auth token"
}

define "component" {
  input "name" {
    type        = string
    description = "app name (Deployment + labels)"
  }
  input "namespace" {
    type        = string
    description = "namespace to create"
  }
  input "service_account" {
    type        = string
    description = "ServiceAccount to create (bound by pod-identity-db-access)"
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
    description = "alpine-based image with psql; aws-cli is added at start"
  }
  input "depends_on" {
    type        = any
    description = "resource addresses in the same stack the Deployment waits for (the Pod Identity association: pods admitted before it get no credentials)"
    default     = []
  }
  input "replicas" {
    type        = number
    description = "Deployment replicas"
    default     = 1
  }
}
