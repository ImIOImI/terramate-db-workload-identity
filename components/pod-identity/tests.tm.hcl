# Plan-only check of the pod role's trust, against mocked providers.
generate_file "tests/pod-identity.tftest.hcl" {
  condition = component.input.account.value.endpoint == ""
  lets {
    cluster = component.input.account.value.cluster_name
    ns      = component.input.namespace.value
    sa      = component.input.service_account.value
  }
  content = <<-EOT
    mock_provider "aws" {
      mock_resource "aws_iam_role" {
        defaults = { arn = "arn:aws:iam::${component.input.account.value.account_id}:role/${component.input.role_name.value}" }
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
          try(s.Condition.StringEquals["aws:RequestTag/eks-cluster-name"], "") == "${let.cluster}"
          && try(s.Condition.StringEquals["aws:RequestTag/kubernetes-namespace"], "") == "${let.ns}"
          && try(s.Condition.StringEquals["aws:RequestTag/kubernetes-service-account"], "") == "${let.sa}"
        ])
        error_message = "pod role must trust only ${let.cluster}/${let.ns}/${let.sa}"
      }
    }
  EOT
}
