#!/usr/bin/env bash
# The platform's onboarding step: apply every service/*/appproject.yaml and
# service/applicationset.yaml to the ci-hub ArgoCD, the ApplicationSet following $APPSET_REVISION instead of main so a pushed branch
# is tested end to end. ArgoCD reads the repo from GitHub, so that revision
# (including the generated overlays) must be pushed.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
rev="${APPSET_REVISION:-$(git rev-parse --abbrev-ref HEAD)}"

export KUBECONFIG
KUBECONFIG="$(./make/kubeconfig.sh tmhs-eks-ci-hub 000000000099)"
for p in service/*/appproject.yaml; do kubectl apply -f "$p"; done
sed -e "s|revision: main|revision: ${rev}|" -e "s|targetRevision: main|targetRevision: ${rev}|" service/applicationset.yaml |
  kubectl apply -f -
echo "ApplicationSet tmdb-services on ci-hub follows ${rev}"
