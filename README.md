# terramate-db-workload-identity

[![ci](https://github.com/ImIOImI/terramate-db-workload-identity/actions/workflows/ci.yml/badge.svg)](https://github.com/ImIOImI/terramate-db-workload-identity/actions/workflows/ci.yml)

A small demo of **Terramate bundles** composing a database and the workload
that uses it, with **no database password anywhere in the workload**:

1. **`postgres-db` bundle**: RDS PostgreSQL with IAM database authentication,
   placed in an EKS spoke's VPC, plus the `rds_iam` login roles.
2. **`db-workload` bundle**: an app on that spoke that logs in with a
   15-minute IAM token, minted from **EKS Pod Identity** credentials.

It plugs into the clusters from
[terramate-eks-hubspoke](https://github.com/ImIOImI/terramate-eks-hubspoke) and
reuses that repo's per-account deploy role, state bucket and lock table. It
creates no clusters or networks of its own.

> **Cost:** one `db.t4g.micro` RDS instance per environment (~$12/mo each),
> on top of the hubspoke clusters. See [Teardown](#teardown).

---

## How it fits together

```mermaid
flowchart LR
  subgraph repo["this repo"]
    S1["_scaffold-db-orders.tm.yml<br/>(BundleInstance)"] --> B1["bundles/postgres-db"]
    S2["_scaffold-workload-orders-api.tm.yml<br/>(BundleInstance)"] --> B2["bundles/db-workload"]
  end
  B1 --> I["stacks/&lt;env&gt;/db/orders/instance"]
  B1 --> U["stacks/&lt;env&gt;/db/orders/users"]
  B2 --> W["stacks/&lt;env&gt;/workloads/orders-api"]
  I -- "outputs-sharing<br/>address, port, secret ARN" --> U
  I -- "outputs-sharing<br/>address, port, db name, resource id" --> W
  U -. "after: db user exists" .-> W
  subgraph hub["terramate-eks-hubspoke (prerequisite)"]
    C["tmhs-eks-&lt;env&gt; cluster, VPC,<br/>tmhs-deploy role, state bucket"]
  end
  C -. "data lookups by name" .-> I
  C -. "data lookups by name" .-> U
  C -. "data lookups by name" .-> W
```

Each `_scaffold-*.tm.yml` is a `BundleInstance` whose `environments:` map fans
the bundle out to `dev` and `prd`, the two hubspoke spokes. `make generate`
turns the two instances into six stacks:

```text
$ terramate list --run-order
stacks/dev/db/orders/instance
stacks/prd/db/orders/instance
stacks/dev/db/orders/users
stacks/prd/db/orders/users
stacks/dev/workloads/orders-api
stacks/prd/workloads/orders-api
```

### The auth path

```mermaid
sequenceDiagram
  participant Pod as orders-api pod<br/>(SA orders-api)
  participant Agent as eks-pod-identity-agent
  participant RDS as RDS PostgreSQL
  Pod->>Agent: credentials for my ServiceAccount
  Agent-->>Pod: tmdb-<env>-orders-api role creds
  Pod->>Pod: aws rds generate-db-auth-token<br/>(SigV4, local, 15 min)
  Pod->>RDS: login orders_api, password = token, sslmode=require
  RDS-->>Pod: ok: IAM allows rds-db:connect on dbuser:<resource-id>/orders_api
```

- **IAM side** (`components/pod-identity-db-access`): a role trusted by
  `pods.eks.amazonaws.com`, allowed `rds-db:connect` on exactly
  `arn:aws:rds-db:<region>:<acct>:dbuser:<db-resource-id>/orders_api`. An
  `aws_eks_pod_identity_association` binds it to the `orders-api/orders-api`
  ServiceAccount. The hubspoke `nodes` stack already installs the
  `eks-pod-identity-agent` add-on.
- **PostgreSQL side** (`components/db-iam-users`): the role must exist in the
  database and hold `rds_iam`. A Kubernetes Job on the spoke creates it
  idempotently. The Job reads the master password from the RDS-managed
  Secrets Manager secret, using its own Pod Identity role scoped to
  `secretsmanager:GetSecretValue` on that one secret. Neither OpenTofu state
  nor CI ever sees the master password, and the database stays private (CI never
  needs network access to it).
- **Network**: the DB security group admits 5432 only from the spoke's EKS
  cluster security group. hubspoke node groups set no launch-template security
  groups, so nodes and VPC-CNI pods carry that group.

## Repo tour

| Path | What |
|---|---|
| `config.tm.hcl` | Account ids/regions (must match hubspoke), derived hubspoke names, provider pins |
| `components/providers` | `terraform` block (S3 backend in the hubspoke bucket under the `tmdb/` prefix), aws provider via `tmhs-deploy`, optional kubernetes provider (exec auth to the spoke) |
| `components/rds-postgres` | Subnet group, SG, `aws_db_instance` with `iam_database_authentication_enabled` + `manage_master_user_password`; sharing outputs |
| `components/db-iam-users` | Pod Identity role + Job that runs `CREATE ROLE … LOGIN; GRANT rds_iam …` |
| `components/db-connection` | Outputs-sharing inputs from a db instance stack (`var.db_address`, `var.db_resource_id`, …) |
| `components/pod-identity-db-access` | Workload IAM role + `rds-db:connect` + Pod Identity association |
| `components/db-client-app` | Namespace, ServiceAccount, Deployment that logs in with a fresh token every 30s |
| `bundles/postgres-db` | `instance` + `users` stacks |
| `bundles/db-workload` | `app` stack: `db-connection` + `pod-identity-db-access` + `db-client-app` |
| `_scaffold-*.tm.yml` | The two hand-written instances |
| `stacks/` | Generated. Do not edit |

### How the workload finds its database

`db-workload` takes `database: orders`, the `name` of a `postgres-db` instance,
and derives everything else from it:

- **Outputs-sharing**: `from_stack_id = "<env>-db-orders-instance"`. Stack ids
  are seeded from stack paths by `make/seed-ids.sh`
  (`stacks/dev/db/orders/instance` → `dev-db-orders-instance`), so both bundles
  can compute them and nothing is hand-wired.
- **Ordering**: `after = ["tag:env-<env>:db-orders:db-users"]`, so the login
  role exists before the first pod starts.

`db_user` must be listed in that database's `iam_users`. Adding a second app
means adding its user to `_scaffold-db-orders.tm.yml` and writing one more
`_scaffold-workload-*.tm.yml`.

## Prerequisites

- [terramate-eks-hubspoke](https://github.com/ImIOImI/terramate-eks-hubspoke)
  applied for `dev` (and `prd` if you want it): bootstrap plus the `eks`
  stacks. This repo looks up `tmhs-eks-<env>` by name and assumes
  `tmhs-deploy`, which has cluster-admin on the spokes.
- The same account ids in `config.tm.hcl` as in hubspoke's.
- Terramate `0.17.x` (CI uses `0.17.4`), OpenTofu `1.13.9`, AWS CLI (the
  kubernetes provider uses `aws eks get-token`).

## Deploy

```bash
make generate              # no-op on a clean clone; run after editing scaffolds/bundles
make deploy ENV=dev        # instance -> users -> orders-api, init+apply per stack
```

`deploy` is the Terramate script in `scripts.tm.hcl`. It runs `tofu init` +
`tofu apply` per stack in graph order with outputs-sharing on, so each
producer is applied before its consumer initialises. The RDS create takes
~5-10 minutes.

### See it work

```bash
aws eks update-kubeconfig --name tmhs-eks-dev \
  --role-arn arn:aws:iam::222222222222:role/tmhs-deploy --region us-east-1

kubectl -n tmdb-dev-orders-db-admin logs job/$(kubectl -n tmdb-dev-orders-db-admin get jobs -o name | cut -d/ -f2)
# ready: orders_api

kubectl -n orders-api logs deploy/orders-api -f
# connected as orders_api, heartbeats=1
# connected as orders_api, heartbeats=2
```

To prove the password-free path is the only way in, delete the association
(`aws eks delete-pod-identity-association …`) and restart the pod. Token
minting then fails and the pod crash-loops.

## Promote dev → prd

`prd` sets `promote_from = "dev"`. Per-environment overrides live under
`environments:` in each scaffold (e.g. `prd` keeps 7 days of backups and runs
2 replicas). To change something in dev first, add it under
`environments.dev.inputs`, apply, then move it up to `spec.inputs`.

## Teardown

```bash
terramate run --reverse --tags env-dev --enable-sharing -- tofu destroy
terramate run --reverse --tags env-prd --enable-sharing -- tofu destroy
```

Destroy this repo's stacks **before** destroying the hubspoke clusters. The
kubernetes provider needs the cluster to delete the namespaces.

## Production deltas

| Demo | Production |
|---|---|
| `apk add aws-cli` at container start | Bake an image, or use an SDK (`boto3` / `@aws-sdk/rds-signer`) in the app |
| `sslmode=require` | `verify-full` with the RDS CA bundle |
| `deletion_protection = false`, `skip_final_snapshot = true` | On, with a final snapshot |
| Workload applied by OpenTofu | Ship the Deployment via the hub's ArgoCD; keep only IAM + association in OpenTofu |
| Single-AZ `db.t4g.micro` | Multi-AZ, sized, Performance Insights |
| Static CI only | Add a plan job. hubspoke's `tmhs-gha-ci` role trusts only that repo, so add this repo to its trust policy first |

## Caveats

- **Not applied against live AWS from this repo yet.** Generation, `tofu fmt`
  and `tofu validate` pass for every stack. Check that `engine_version`
  (`17.6`) is offered in your region first:
  `aws rds describe-db-engine-versions --engine postgres --engine-version 17.6`.
- **Data lookups, not sharing, for hubspoke resources.** Outputs-sharing works
  only inside one repo, so the cluster, VPC and private subnets
  (`kubernetes.io/role/internal-elb=1`) are looked up by name at plan time. A
  plan therefore needs the spoke to exist.
- **Greenfield previews** need `--enable-sharing --mock-on-fail` until the
  instance stack is applied. Mocks feed only resource arguments, never data
  lookups.
