#!/usr/bin/env bash
# Stand up hubspoke's local ci-hub (ArgoCD) and its ci-dev spoke from a pinned
# checkout in .hubspoke/. ci-prd is not needed here.
set -euo pipefail
repo="$1" ref="$2"
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ ! -d .hubspoke/.git ]]; then
  git clone -q "$repo" .hubspoke
fi
git -C .hubspoke fetch -q origin "$ref"
git -C .hubspoke checkout -q "$ref"

cd .hubspoke
terramate script run --tags env-ci-hub,env-ci-dev deploy
