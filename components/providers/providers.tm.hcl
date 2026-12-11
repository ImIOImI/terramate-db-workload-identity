generate_hcl "_tmgen-terraform.tf" {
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
        region         = let.acct.region
        bucket         = let.acct.state_bucket
        key            = "${component.input.state_key_prefix.value}/stacks/by-id/${terramate.stack.id}/terraform.tfstate"
        encrypt        = true
        dynamodb_table = let.acct.lock_table
        assume_role {
          role_arn = let.acct.deploy_role_arn
        }
      }
    }
  }
}

generate_file ".opentofu-version" {
  content = "${component.input.tofu_version.value}\n"
}

generate_hcl "_tmgen-provider-aws.tf" {
  content {
    provider "aws" {
      region = component.input.account.value.region
      assume_role {
        role_arn = component.input.account.value.deploy_role_arn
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
  condition = component.input.kubernetes.value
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
          "--role-arn", let.acct.deploy_role_arn,
        ]
      }
    }
  }
}
