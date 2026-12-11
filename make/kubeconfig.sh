#!/usr/bin/env bash
# kubeconfig for a MiniStack cluster: make/kubeconfig.sh <cluster> <account> [role-arn]
# Without a role: the account's root key (the cluster creator, hence admin).
# With one: that role, through its EKS access entry. Tokens come from
# make/eks-token.sh.
set -euo pipefail
cluster=$1 account=$2 role=${3:-}
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="$root/.ministack/${cluster}${role:+-${role##*/}}.kubeconfig"
mkdir -p "$(dirname "$out")"
AWS_ACCESS_KEY_ID=$account AWS_SECRET_ACCESS_KEY=test AWS_REGION=us-east-1 AWS_ENDPOINT_URL=http://localhost:4566 \
  aws eks update-kubeconfig --name "$cluster" --kubeconfig "$out" >/dev/null
# JSON, so the numeric-looking account id stays a string for kubectl.
python3 - "$out" "$root/make/eks-token.sh" "$cluster" "$account" "$role" <<'PY'
import json, sys, yaml
path, cmd, cluster, account, role = sys.argv[1:6]
cfg = yaml.safe_load(open(path))
for u in cfg["users"]:
    u["user"]["exec"] = {
        "apiVersion": "client.authentication.k8s.io/v1beta1",
        "command": cmd,
        "args": [cluster, account] + ([role] if role else []),
        "interactiveMode": "Never",
    }
json.dump(cfg, open(path, "w"))
PY
echo "$out"
