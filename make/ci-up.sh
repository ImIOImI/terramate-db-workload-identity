#!/usr/bin/env bash
# MiniStack with AUTH=true: SigV4, IAM policies, EKS access entries and the
# rds-db:connect check on RDS IAM logins are all enforced. The docker socket
# lets it run real k3s and Postgres containers.
set -euo pipefail
name=ministack
image="${MINISTACK_IMAGE:-ministackorg/ministack:1.6.1}"

if [[ -z "$(docker ps -q --filter "name=^${name}$")" ]]; then
  docker rm -f "$name" >/dev/null 2>&1 || true
  docker run -d --name "$name" -p 4566:4566 -e AUTH=true \
    -v /var/run/docker.sock:/var/run/docker.sock "$image" >/dev/null
fi

for _ in $(seq 1 90); do
  [[ "$(docker inspect -f '{{.State.Health.Status}}' "$name" 2>/dev/null)" == healthy ]] && { echo "ministack healthy ($image, AUTH=true)"; exit 0; }
  sleep 1
done
echo "ministack did not become healthy" >&2
docker logs "$name" | tail -50 >&2
exit 1
