#!/usr/bin/env bash
# End-to-end checks against the MiniStack ci-dev environment (make ci).
#
#   1. The IAM wall: as tmdb-deploy (what a developer holding tmdb-developer
#      becomes) this project's state is readable and hubspoke's is not.
#   2. The app: the hub ArgoCD deploys service/orders-api/kustomize/ci-dev
#      through service/applicationset.yaml, and orders-api serves real
#      requests, logged in as orders_api with an IAM token from its own role.
#   3. The database refuses everything else: a token from an identity without
#      rds-db:connect, and a plain password.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

ACCT=000000000098
REGION=us-east-1
CLUSTER=tmhs-eks-ci-dev
export AWS_ACCESS_KEY_ID=$ACCT AWS_SECRET_ACCESS_KEY=test AWS_REGION=$REGION AWS_ENDPOINT_URL=http://localhost:4566
unset AWS_SESSION_TOKEN AWS_PROFILE

failures=0
pass() { echo "PASS  $*"; }
fail() { echo "FAIL  $*"; failures=$((failures + 1)); }
expect_ok()   { local what=$1; shift; if out=$("$@" 2>&1); then pass "$what"; else fail "$what"; echo "$out" | tail -5; fi; }
expect_deny() { local what=$1; shift; if out=$("$@" 2>&1); then fail "$what (was allowed)"; else pass "$what"; fi; }

creds=$(aws sts assume-role --role-arn "arn:aws:iam::$ACCT:role/tmdb-deploy" --role-session-name e2e-developer --query Credentials --output json)
as_developer() {
  AWS_ACCESS_KEY_ID=$(jq -r .AccessKeyId <<<"$creds") \
  AWS_SECRET_ACCESS_KEY=$(jq -r .SecretAccessKey <<<"$creds") \
  AWS_SESSION_TOKEN=$(jq -r .SessionToken <<<"$creds") "$@"
}

echo "── 1. IAM wall (as tmdb-deploy)"
expect_ok   "reads this project's state"            as_developer aws s3 ls "s3://tmdb-state-ci-dev-$ACCT/stacks/by-id/service-orders-api-infra-ci-dev-db-orders-instance/"
# Control: the object exists, so the deny below is IAM, not a missing key.
expect_ok   "hubspoke's state exists (as the account admin)" aws s3 cp "s3://tmhs-state-ci-dev-$ACCT/stacks/by-id/ci-dev-eks-cluster/terraform.tfstate" -
expect_deny "cannot list hubspoke's state bucket"    as_developer aws s3 ls "s3://tmhs-state-ci-dev-$ACCT/"
expect_deny "cannot read hubspoke's state"           as_developer aws s3 cp "s3://tmhs-state-ci-dev-$ACCT/stacks/by-id/ci-dev-eks-cluster/terraform.tfstate" -
expect_deny "cannot assume hubspoke's deploy role"   as_developer aws sts assume-role --role-arn "arn:aws:iam::$ACCT:role/tmhs-deploy" --role-session-name e2e
expect_deny "cannot create a pod role without the boundary" \
  as_developer aws iam create-role --role-name "tmdb-ci-dev-e2e-unbounded" \
    --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"pods.eks.amazonaws.com"},"Action":"sts:AssumeRole"}]}'

echo "── 2. orders-api, deployed by the hub ArgoCD"
hub_kc=$(./make/kubeconfig.sh tmhs-eks-ci-hub 000000000099)
app_state() { KUBECONFIG=$hub_kc kubectl -n argocd get application orders-api-ci-dev \
  -o jsonpath='{.status.sync.status}/{.status.health.status}' 2>/dev/null || true; }
for _ in $(seq 1 60); do [[ $(app_state) == Synced/Healthy ]] && break; sleep 10; done
[[ $(app_state) == Synced/Healthy ]] && pass "Application orders-api-ci-dev Synced/Healthy" || {
  fail "Application orders-api-ci-dev is '$(app_state)'"
  KUBECONFIG=$hub_kc kubectl -n argocd get application orders-api-ci-dev -o yaml | sed -n '/^status:/,$p' | head -60
}

project=$(KUBECONFIG=$hub_kc kubectl -n argocd get application orders-api-ci-dev -o jsonpath='{.spec.project}' 2>/dev/null || true)
[[ $project == tmdb-orders-api ]] && pass "runs in its own AppProject tmdb-orders-api" || fail "AppProject is '$project'"

# The project refuses every destination but orders-api's own namespace on spokes.
spoke_server=$(KUBECONFIG=$hub_kc kubectl -n argocd get application orders-api-ci-dev -o jsonpath='{.spec.destination.server}' 2>/dev/null || true)
expect_project_refuses() { # $1 = what, $2 = server, $3 = namespace
  local name="e2e-forbidden-$RANDOM" msg=""
  KUBECONFIG=$hub_kc kubectl apply -f - >/dev/null <<YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata: { name: $name, namespace: argocd }
spec:
  project: tmdb-orders-api
  source:
    repoURL: https://github.com/ImIOImI/terramate-db-workload-identity.git
    targetRevision: HEAD
    path: service/orders-api/kustomize/ci-dev
  destination: { server: "$2", namespace: "$3" }
YAML
  for _ in $(seq 1 12); do
    msg=$(KUBECONFIG=$hub_kc kubectl -n argocd get application "$name" \
      -o jsonpath='{range .status.conditions[?(@.type=="InvalidSpecError")]}{.message}{end}' 2>/dev/null || true)
    [[ -n $msg ]] && break; sleep 5
  done
  KUBECONFIG=$hub_kc kubectl -n argocd delete application "$name" --wait=false >/dev/null 2>&1 || true
  [[ $msg == *"do not match any of the allowed destinations"* ]] && pass "$1" || fail "$1 (condition: '${msg:-none}')"
}
expect_project_refuses "project refuses kube-system on a spoke"   "$spoke_server" kube-system
expect_project_refuses "project refuses the argocd namespace"     "$spoke_server" argocd
expect_project_refuses "project refuses the hub cluster itself"   https://kubernetes.default.svc orders-api
expect_project_refuses "project refuses the db-admin namespace"   "$spoke_server" tmdb-ci-dev-orders-db-admin
expect_project_refuses "project refuses another service's namespace" "$spoke_server" other-service

# Everything below talks to the spoke as tmdb-deploy, through its own access entry.
export KUBECONFIG
KUBECONFIG=$(./make/kubeconfig.sh "$CLUSTER" "$ACCT" "arn:aws:iam::$ACCT:role/tmdb-deploy")

job_ns=tmdb-ci-dev-orders-db-admin
expect_ok "db-users job succeeded" kubectl -n "$job_ns" wait --for=condition=complete job --all --timeout=60s
expect_ok "orders-api rolled out" kubectl -n orders-api rollout status deploy/orders-api --timeout=120s

kubectl -n orders-api port-forward svc/orders-api 18080:80 >/dev/null 2>&1 &
pf=$!
trap 'kill $pf 2>/dev/null || true' EXIT
for _ in $(seq 1 30); do curl -fs localhost:18080/healthz >/dev/null 2>&1 && break; sleep 1; done

expect_ok "GET /healthz" curl -fs localhost:18080/healthz
created=$(curl -fs -XPOST localhost:18080/orders -d '{"item":"widget","quantity":3}' || true)
[[ $(jq -r .item <<<"$created" 2>/dev/null) == widget ]] && pass "POST /orders" || fail "POST /orders: $created"
orders=$(curl -fs localhost:18080/orders || true)
[[ $(jq '[.[] | select(.item == "widget")] | length' <<<"$orders" 2>/dev/null) -ge 1 ]] && pass "GET /orders returns it" || fail "GET /orders: $orders"
who=$(curl -fs localhost:18080/whoami || true)
[[ $(jq -r .db_user <<<"$who" 2>/dev/null) == orders_api ]] && pass "logged in as orders_api" || fail "whoami: $who"
[[ $(jq -r .aws_identity <<<"$who" 2>/dev/null) == *assumed-role/tmdb-ci-dev-orders-api/* ]] && pass "as its own role tmdb-ci-dev-orders-api" || fail "whoami: $who"

echo "── 3. the database refuses anything else"
read -r host port < <(aws rds describe-db-instances --db-instance-identifier tmdb-ci-dev-orders \
  --query 'DBInstances[0].Endpoint.[Address,Port]' --output text)
psql_in_cluster() { # $1 = password
  kubectl -n orders-api run "psql-e2e-$RANDOM" --rm -i --restart=Never --quiet --image=postgres:17-alpine \
    --env "PGPASSWORD=$1" -- psql "host=$host port=$port dbname=orders user=orders_api sslmode=require" -tAc 'select 1'
}
# tmdb-deploy holds no rds-db:connect, so its token must be refused even
# though it is a valid, correctly signed token for orders_api.
foreign_token=$(as_developer aws rds generate-db-auth-token --hostname "$host" --port "$port" --username orders_api)
# Refused by authentication, not by TLS or the network.
expect_auth_refused() {
  local what=$1 out
  if out=$(psql_in_cluster "$2" 2>&1); then fail "$what (logged in)"
  elif grep -qi "authentication failed" <<<"$out"; then pass "$what"
  else fail "$what (refused for another reason)"; echo "$out" | tail -3
  fi
}
expect_auth_refused "token from an identity without rds-db:connect" "$foreign_token"
expect_auth_refused "plain password for orders_api"                 "not-a-token"

echo
if ((failures)); then echo "$failures check(s) failed"; exit 1; fi
echo "all checks passed"
