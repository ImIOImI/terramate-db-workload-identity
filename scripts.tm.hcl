# Per-stack init + apply in graph order, so each outputs-sharing producer is
# applied before its consumer is initialised.
#
#   terramate script run --tags env-dev deploy
script "deploy" {
  description = "init + apply each selected stack in dependency order"
  job {
    name = "apply"
    commands = [
      ["tofu", "init", "-input=false", { enable_sharing = true }],
      ["tofu", "apply", "-input=false", "-auto-approve", { enable_sharing = true }],
    ]
  }
}
