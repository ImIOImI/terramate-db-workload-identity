globals {
  # Must match terramate-eks-hubspoke's config.tm.hcl: account ids, regions and
  # project_prefix locate its clusters, deploy role and state bucket.
  hubspoke_prefix = "tmhs"
  envs = {
    dev = { account_id = "222222222222", region = "us-east-1" }
    prd = { account_id = "333333333333", region = "us-east-1" }
  }

  project_prefix = "tmdb"
  tofu_version   = "1.13.9"

  accounts = {
    for env, cfg in global.envs : env => {
      account_id      = cfg.account_id
      region          = cfg.region
      cluster_name    = "${global.hubspoke_prefix}-eks-${env}"
      deploy_role_arn = "arn:aws:iam::${cfg.account_id}:role/${global.hubspoke_prefix}-deploy"
      state_bucket    = "${global.hubspoke_prefix}-state-${env}-${cfg.account_id}"
      lock_table      = "${global.hubspoke_prefix}-locks-${env}"
    }
  }

  terraform = {
    providers = {
      aws        = { source = "hashicorp/aws", version = "~> 6.52" }
      kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.38" }
    }
  }
}
