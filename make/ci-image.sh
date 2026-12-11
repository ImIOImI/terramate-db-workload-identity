#!/usr/bin/env bash
# Build app/ as orders-api:local and import it into the ci-dev k3s node, so the
# Deployment (image_pull_policy Never) needs no registry.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
cluster="${CI_CLUSTER:-tmhs-eks-ci-dev}"

docker build -q -t orders-api:local app >/dev/null
node="$(docker ps --format '{{.Names}}' | grep -E "ministack-eks-.*-${cluster}\$" | head -1)"
[[ -n $node ]] || { echo "no k3s container for $cluster (make ci-spoke)" >&2; exit 1; }
docker save orders-api:local | docker exec -i "$node" ctr -n k8s.io images import - >/dev/null
echo "orders-api:local imported into $node"
