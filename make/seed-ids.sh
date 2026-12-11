#!/usr/bin/env bash
# Rewrite every generated stack.tm.hcl with an id derived from its path:
#   service/orders-api/infra/dev/db/orders/instance
#     -> service-orders-api-infra-dev-db-orders-instance
# Bundles compute the same ids for from_stack_id, so outputs-sharing needs no
# hand-wired ids. Changing an id moves the stack's state key: run before first apply.
#
#   make/seed-ids.sh          rewrite
#   make/seed-ids.sh --check  exit 1 if any id would change
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

drift=0
for dir in $(terramate list); do
  id="${dir//\//-}"
  want="$(printf 'stack {\n  id = "%s"\n}' "$id")"
  [[ "$(cat "$dir/stack.tm.hcl")" == "$want" ]] && continue
  if [[ ${1:-} == --check ]]; then
    echo "id drift: $dir (want $id)"
    drift=1
  else
    printf '%s\n' "$want" >"$dir/stack.tm.hcl"
    echo "seeded $dir -> $id"
  fi
done
exit "$drift"
