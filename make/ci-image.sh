#!/usr/bin/env bash
# Prepare the ci-dev k3s for this project:
#   - build service/orders-api/src as orders-api:local and import it into the
#     node (the generated ci-dev overlay sets imagePullPolicy: Never)
#   - a selector-less Service ministack/ministack pointing at the MiniStack
#     container, which is global.ministack_in_cluster_endpoint for pods
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
cluster="${CI_CLUSTER:-tmhs-eks-ci-dev}" account="${CI_ACCOUNT:-000000000098}"

docker build -q -t orders-api:local service/orders-api/src >/dev/null
node="$(docker ps --format '{{.Names}}' | grep -E "ministack-eks-.*-${cluster}\$" | head -1)"
[[ -n $node ]] || { echo "no k3s container for $cluster (make ci-spoke)" >&2; exit 1; }
docker save orders-api:local | docker exec -i "$node" ctr -n k8s.io images import - >/dev/null
echo "orders-api:local imported into $node"

ip="$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' ministack)"
KUBECONFIG="$(./make/kubeconfig.sh "$cluster" "$account")" kubectl apply -f - <<YAML
apiVersion: v1
kind: Namespace
metadata: { name: ministack }
---
apiVersion: v1
kind: Service
metadata: { name: ministack, namespace: ministack }
spec:
  ports: [{ name: api, port: 4566, targetPort: 4566 }]
---
apiVersion: v1
kind: Endpoints
metadata: { name: ministack, namespace: ministack }
subsets:
  - addresses: [{ ip: "$ip" }]
    ports: [{ name: api, port: 4566 }]
YAML
