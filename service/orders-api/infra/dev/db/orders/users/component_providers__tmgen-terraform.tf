// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

terraform {
  required_version = "1.13.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.52"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38"
    }
  }
  backend "s3" {
    assume_role = {
      role_arn = "arn:aws:iam::222222222222:role/tmdb-deploy"
    }
    bucket       = "tmdb-state-dev-222222222222"
    encrypt      = true
    key          = "stacks/by-id/service-orders-api-infra-dev-db-orders-users/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }
}
