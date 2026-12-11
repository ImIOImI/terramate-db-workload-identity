globals {
  # Must match terramate-eks-hubspoke's config.tm.hcl: account ids, regions and
  # project_prefix locate its clusters, deploy role and state bucket.
  hubspoke_prefix = "tmhs"
  envs = {
    dev = { account_id = "222222222222", region = "us-east-1" }
    prd = { account_id = "333333333333", region = "us-east-1" }

    # hubspoke's local MiniStack spoke (MINISTACK.md). `endpoint` makes an env
    # local; the 12-digit account id doubles as MiniStack's root access key.
    "ci-dev" = { account_id = "000000000098", region = "us-east-1", endpoint = "http://localhost:4566" }
  }

  project_prefix = "tmdb"
  tofu_version   = "1.13.9"

  accounts = {
    for env, cfg in global.envs : env => {
      account_id   = cfg.account_id
      region       = cfg.region
      endpoint     = tm_try(cfg.endpoint, "")
      cluster_name = "${global.hubspoke_prefix}-eks-${env}"

      # This project's own IAM + state, created by account-bootstrap and
      # unrelated to hubspoke's tmhs-deploy role and tmhs-state bucket.
      state_bucket          = "${global.project_prefix}-state-${env}-${cfg.account_id}"
      deploy_role_arn       = "arn:aws:iam::${cfg.account_id}:role/${global.project_prefix}-deploy"
      pod_boundary_arn      = "arn:aws:iam::${cfg.account_id}:policy/${global.project_prefix}-pod-boundary"
      db_admin_boundary_arn = "arn:aws:iam::${cfg.account_id}:policy/${global.project_prefix}-db-admin-boundary"
    }
  }

  # MiniStack as pods in k3s reach it: a selector-less Service that
  # make/ci-image.sh points at the MiniStack container.
  ministack_in_cluster_endpoint = "http://ministack.ministack.svc.cluster.local:4566"

  ministack_services = ["s3", "dynamodb", "iam", "sts", "ec2", "eks", "rds", "secretsmanager"]

  terraform = {
    providers = {
      aws        = { source = "hashicorp/aws", version = "~> 6.52" }
      kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.38" }
      # local envs only: the master password RDS would otherwise manage
      random = { source = "hashicorp/random", version = "~> 3.7" }
    }
  }
}
