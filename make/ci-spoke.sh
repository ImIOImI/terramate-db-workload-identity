#!/usr/bin/env bash
# Stand up hubspoke's local ci-dev spoke from a pinned checkout: the ci-hub
# bootstrap it depends on, then ci-dev's bootstrap, network, cluster and nodes.
# Its provisioning stack (ArgoCD registration) is not needed here.
set -euo pipefail
repo="$1" ref="$2"
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ ! -d .hubspoke/.git ]]; then
  git clone -q "$repo" .hubspoke
fi
git -C .hubspoke fetch -q origin "$ref"
git -C .hubspoke checkout -q "$ref"

cd .hubspoke
terramate script run --tags env-ci-hub:bootstrap,env-ci-dev --no-tags provisioning deploy
