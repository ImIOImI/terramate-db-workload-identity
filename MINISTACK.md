# MiniStack: the whole project, locally and in CI

`make ci` runs every stack in this repo for the `ci-dev` environment against
[MiniStack](https://ministack.org), on top of terramate-eks-hubspoke's own
local `ci-hub` (ArgoCD) and `ci-dev` (spoke), then runs `make/e2e.sh`. No AWS
account. The `ministack` workflow does the same on every PR.

| Step | Target | What happens |
|---|---|---|
| 1 | `ci-up` | MiniStack `1.6.1` with **`AUTH=true`** and the Docker socket |
| 2 | `ci-spoke` | hubspoke at a pinned commit (`HUBSPOKE_REF`, 5e39fdb) in `.hubspoke/`: `ci-hub` with ArgoCD, `ci-dev` registered to it |
| 3 | `ci-bootstrap` | `infra/ci-dev/bootstrap` on the account's root key: `tmdb-state-ci-dev-…`, `tmdb-deploy`, boundary, access entry |
| 4 | `ci-image` | build `orders-api:local` into the ci-dev k3s node; in-cluster Service `ministack/ministack` |
| 5 | `ci-deploy` | db instance, db users, workload, **as `tmdb-deploy`** |
| 6 | `ci-argo` | apply `service/*/appproject.yaml` + `service/applicationset.yaml` to the ci-hub ArgoCD at `APPSET_REVISION` (default: your branch, which must be pushed) |
| 7 | `ci-test` | `make/e2e.sh` |

## What is real here

- **Postgres** is a real container. MiniStack routes logins of `rds_iam`
  members through its IAM broker: TLS required, the token's SigV4 signature
  verified, and (with `AUTH=true`) **`rds-db:connect` evaluated against the
  caller's policies**, so the negative tests mean something.
- **IAM** is enforced: every stack after bootstrap assumes `tmdb-deploy` and
  succeeds only if its policy allows what the stack does. The e2e test also
  checks the explicit denies on hubspoke's state and roles.
- **Kubernetes** is real k3s. `kubectl` and the OpenTofu kubernetes provider
  authenticate with `aws eks get-token` as `tmdb-deploy`, checked by
  MiniStack's TokenReview webhook against the role's EKS access entry, the
  same path as real EKS.
- **ArgoCD** is hubspoke's real hub install; it reads this repo from GitHub
  and deploys `service/orders-api/kustomize/ci-dev` to the spoke.

## What differs, and why

All local variants are separate `generate_hcl` blocks or generated-overlay
branches selected by `account.endpoint`, so the real environments' generated
code never mentions MiniStack.

| Real AWS | MiniStack | Why |
|---|---|---|
| Pod Identity agent hands the pod its role's credentials | An IAM user `tmdb-ci-dev-*-podid-shim` that may only `sts:AssumeRole` the same role; its keys go into Secret `<sa>-aws-config`, which the pod mounts as `AWS_CONFIG_FILE` (`role_arn` + `source_profile`) | MiniStack stores Pod Identity associations but never delivers credentials. The pod still acts **as the role**, so the role's policies are what get tested. |
| `manage_master_user_password` (RDS-managed secret) | `random_password` stored in a `tmdb-ci-dev-orders-master-*` secret with the same `{username, password}` shape | MiniStack implements managed master passwords for clusters only. |
| AWS endpoints | `AWS_ENDPOINT_URL` and `AWS_ENDPOINT_URL_STS` → `http://ministack.ministack.svc.cluster.local:4566`, a selector-less Service `make ci-image` points at the MiniStack container | Pods cannot reach `localhost:4566`. The `_STS` one is needed because the Go SDK's assume-role credential client ignores `AWS_ENDPOINT_URL` and would call real STS. |
| Image from GHCR | `orders-api:local`, imported into the node, `imagePullPolicy: Never` | No registry needed, and the PR's own code is what runs. |
| `tmdb-deploy`'s RDS statement scoped to `db:`/`subgrp:tmdb-<env>-*` | plus `MiniStackRdsUnscopedCalls`: subnet-group and tagging calls on `*` | MiniStack authorizes RDS calls that name no instance or cluster against `*` instead of their own ARN. |
| Bootstrap state in S3 after migration | Bootstrap state stays local (gitignored) | Throwaway environment. |

## Requirements

Docker with the socket mountable, ports `4566` and hubspoke's k3s ports
(`16443`+), and internet access (ArgoCD clones GitHub; k3s pulls
`postgres:17-alpine`). `make ci-down` removes everything.
