terramate {
  required_version = ">= 0.17.0, < 0.18.0"

  config {
    git {
      default_remote = "origin"
      default_branch = "main"
    }
    telemetry { enabled = false }
    experiments = ["outputs-sharing", "scripts"]
  }
}

# Only the hubspoke spokes: workloads (and the databases they use) live on
# spoke clusters; the infra hub runs ArgoCD only.
environment {
  id          = "dev"
  name        = "Development"
  description = "dev spoke (tmhs-eks-dev)"
}

environment {
  id           = "prd"
  name         = "Production"
  description  = "prd spoke (tmhs-eks-prd)"
  promote_from = "dev"
}

environment {
  id          = "ci-dev"
  name        = "Local CI Dev"
  description = "hubspoke's MiniStack spoke (tmhs-eks-ci-dev); see MINISTACK.md"
}
