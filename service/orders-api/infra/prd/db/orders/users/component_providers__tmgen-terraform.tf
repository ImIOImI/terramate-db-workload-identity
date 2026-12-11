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
      role_arn = "arn:aws:iam::333333333333:role/tmdb-deploy"
    }
    bucket       = "tmdb-state-prd-333333333333"
    encrypt      = true
    key          = "stacks/by-id/service-orders-api-infra-prd-db-orders-users/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }
}
