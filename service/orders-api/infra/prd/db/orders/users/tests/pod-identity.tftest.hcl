mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::333333333333:role/tmdb-prd-orders-db-admin" }
  }
}
mock_provider "kubernetes" {}

variables {
  db_address        = "mock.rds.example.com"
  db_port           = 5432
  db_name           = "mock"
  db_resource_id    = "db-MOCK"
  master_secret_arn = "arn:aws:secretsmanager:us-east-1:000000000000:secret:mock"
}

run "trust_pinned_to_service_account" {
  command = plan

  assert {
    condition = alltrue([for s in jsondecode(aws_iam_role.pod.assume_role_policy).Statement :
      try(s.Condition.StringEquals["aws:RequestTag/eks-cluster-name"], "") == "tmhs-eks-prd"
      && try(s.Condition.StringEquals["aws:RequestTag/kubernetes-namespace"], "") == "tmdb-prd-orders-db-admin"
      && try(s.Condition.StringEquals["aws:RequestTag/kubernetes-service-account"], "") == "db-admin"
    ])
    error_message = "pod role must trust only tmhs-eks-prd/tmdb-prd-orders-db-admin/db-admin"
  }
}
