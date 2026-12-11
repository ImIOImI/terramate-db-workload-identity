// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

provider "aws" {
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::222222222222:role/tmdb-deploy"
  }
  default_tags {
    tags = {
      App     = "orders-api"
      Env     = "dev"
      Project = "terramate-db-workload-identity"
    }
  }
}
