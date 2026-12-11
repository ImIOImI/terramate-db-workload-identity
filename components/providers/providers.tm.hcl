# Each block has a real-AWS and a local (MiniStack) variant, selected by
# account.endpoint, so real stacks' generated code never mentions MiniStack.
# Both assume input.role_arn when set: with AUTH=true MiniStack evaluates its
# policies.

generate_hcl "_tmgen-terraform.tf" {
  condition = component.input.state_backend.value == "s3" && component.input.account.value.endpoint == ""
  content {
    terraform {
      required_version = component.input.tofu_version.value
      tm_dynamic "required_providers" {
        attributes = {
          for k, v in component.input.providers.value : k => {
            source  = v.source
            version = v.version
          }
        }
      }
      backend "s3" {
        region       = component.input.account.value.region
        bucket       = component.input.state_bucket.value
        key          = "${component.input.state_key_prefix.value}/${terramate.stack.id}/terraform.tfstate"
        encrypt      = true
        use_lockfile = true
        assume_role {
          role_arn = component.input.role_arn.value
        }
      }
    }
  }
}

generate_hcl "_tmgen-terraform.tf" {
  condition = component.input.state_backend.value == "s3" && component.input.account.value.endpoint != ""
  lets {
    acct = component.input.account.value
  }
  content {
    terraform {
      required_version = component.input.tofu_version.value
      tm_dynamic "required_providers" {
        attributes = {
          for k, v in component.input.providers.value : k => {
            source  = v.source
            version = v.version
          }
        }
      }
      backend "s3" {
        region                      = let.acct.region
        bucket                      = component.input.state_bucket.value
        key                         = "${component.input.state_key_prefix.value}/${terramate.stack.id}/terraform.tfstate"
        encrypt                     = true
        use_lockfile                = true
        access_key                  = let.acct.account_id
        secret_key                  = "test"
        use_path_style              = true
        skip_credentials_validation = true
        skip_metadata_api_check     = true
        skip_requesting_account_id  = true
        endpoints = {
          for svc in ["s3", "dynamodb", "iam", "sts"] : svc => let.acct.endpoint
        }
        assume_role {
          role_arn = component.input.role_arn.value
        }
      }
    }
  }
}

generate_hcl "_tmgen-terraform.tf" {
  condition = component.input.state_backend.value == "local"
  content {
    terraform {
      required_version = component.input.tofu_version.value
      tm_dynamic "required_providers" {
        attributes = {
          for k, v in component.input.providers.value : k => {
            source  = v.source
            version = v.version
          }
        }
      }
      backend "local" {}
    }
  }
}

generate_file ".opentofu-version" {
  content = "${component.input.tofu_version.value}\n"
}

generate_hcl "_tmgen-provider-aws.tf" {
  condition = component.input.account.value.endpoint == ""
  content {
    provider "aws" {
      region = component.input.account.value.region
      tm_dynamic "assume_role" {
        condition  = component.input.role_arn.value != ""
        attributes = { role_arn = component.input.role_arn.value }
      }
      default_tags {
        tags = component.input.default_tags.value
      }
    }
  }
}

generate_hcl "_tmgen-provider-aws.tf" {
  condition = component.input.account.value.endpoint != ""
  lets {
    acct = component.input.account.value
  }
  content {
    provider "aws" {
      region                      = let.acct.region
      access_key                  = let.acct.account_id
      secret_key                  = "test"
      s3_use_path_style           = true
      skip_credentials_validation = true
      skip_metadata_api_check     = true
      skip_requesting_account_id  = true
      tm_dynamic "assume_role" {
        condition  = component.input.role_arn.value != ""
        attributes = { role_arn = component.input.role_arn.value }
      }
      tm_dynamic "endpoints" {
        attributes = {
          for svc in global.ministack_services : svc => let.acct.endpoint
        }
      }
      default_tags {
        tags = component.input.default_tags.value
      }
    }
  }
}

# The spoke cluster is owned by terramate-eks-hubspoke, so it is looked up live
# rather than shared; it must exist before any stack here can plan.
generate_hcl "_tmgen-provider-kubernetes.tf" {
  condition = component.input.kubernetes.value && component.input.account.value.endpoint == ""
  lets {
    acct = component.input.account.value
  }
  content {
    data "aws_eks_cluster" "spoke" {
      name = let.acct.cluster_name
    }

    provider "kubernetes" {
      host                   = data.aws_eks_cluster.spoke.endpoint
      cluster_ca_certificate = base64decode(data.aws_eks_cluster.spoke.certificate_authority[0].data)
      exec {
        api_version = "client.authentication.k8s.io/v1beta1"
        command     = "aws"
        args = [
          "eks", "get-token",
          "--cluster-name", let.acct.cluster_name,
          "--region", let.acct.region,
          "--role-arn", component.input.role_arn.value,
        ]
      }
    }
  }
}

# MiniStack's k3s checks exec tokens through its TokenReview webhook and, with
# AUTH=true, applies the role's EKS access entry.
generate_hcl "_tmgen-provider-kubernetes.tf" {
  condition = component.input.kubernetes.value && component.input.account.value.endpoint != ""
  lets {
    acct = component.input.account.value
  }
  content {
    data "aws_eks_cluster" "spoke" {
      name = let.acct.cluster_name
    }

    provider "kubernetes" {
      host                   = data.aws_eks_cluster.spoke.endpoint
      cluster_ca_certificate = base64decode(data.aws_eks_cluster.spoke.certificate_authority[0].data)
      exec {
        api_version = "client.authentication.k8s.io/v1beta1"
        command     = "aws"
        args = [
          "eks", "get-token",
          "--cluster-name", let.acct.cluster_name,
          "--region", let.acct.region,
          "--role-arn", component.input.role_arn.value,
          "--endpoint-url", let.acct.endpoint,
        ]
        env = {
          AWS_ACCESS_KEY_ID     = let.acct.account_id
          AWS_SECRET_ACCESS_KEY = "test"
          AWS_ENDPOINT_URL_STS  = let.acct.endpoint
        }
      }
    }

    # MiniStack as pods see it (its Docker bridge address), not localhost.
    variable "ministack_internal_endpoint" {
      type        = string
      description = "set by make ci-deploy"
    }
  }
}
