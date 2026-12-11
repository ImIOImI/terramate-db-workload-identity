#!/usr/bin/env bash
# kubeconfig for a MiniStack cluster as its account's root key (the cluster
# creator, hence admin): make/kubeconfig.sh <cluster> <account> [role-arn]
# With a role ARN, kubectl authenticates as that role instead (through its
# EKS access entry, enforced by MiniStack's token webhook).
set -euo pipefail
cluster=$1 account=$2 role=${3:-}
out="$(dirname "${BASH_SOURCE[0]}")/../.ministack/${cluster}${role:+-${role##*/}}.kubeconfig"
mkdir -p "$(dirname "$out")"
AWS_ACCESS_KEY_ID=$account AWS_SECRET_ACCESS_KEY=test AWS_REGION=us-east-1 AWS_ENDPOINT_URL=http://localhost:4566 \
  aws eks update-kubeconfig --name "$cluster" --kubeconfig "$out" ${role:+--role-arn "$role"} >/dev/null
# get-token runs at kubectl time: give it the same account and endpoint.
python3 - "$out" "$account" <<'PY'
import json, sys, yaml
path, account = sys.argv[1], sys.argv[2]
cfg = yaml.safe_load(open(path))
for u in cfg["users"]:
    u["user"]["exec"]["env"] = [
        {"name": "AWS_ACCESS_KEY_ID", "value": account},
        {"name": "AWS_SECRET_ACCESS_KEY", "value": "test"},
        {"name": "AWS_ENDPOINT_URL", "value": "http://localhost:4566"},
    ]
# JSON, so the numeric-looking account id stays a string for kubectl.
json.dump(cfg, open(path, "w"))
PY
echo "$out"
