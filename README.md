# terramate-db-workload-identity

[![ci](https://github.com/ImIOImI/terramate-db-workload-identity/actions/workflows/ci.yml/badge.svg)](https://github.com/ImIOImI/terramate-db-workload-identity/actions/workflows/ci.yml)
[![ministack](https://github.com/ImIOImI/terramate-db-workload-identity/actions/workflows/ministack.yml/badge.svg)](https://github.com/ImIOImI/terramate-db-workload-identity/actions/workflows/ministack.yml)

A demo of **Terramate bundles** composing a service, its database and its AWS
identity on the EKS spokes from
[terramate-eks-hubspoke](https://github.com/ImIOImI/terramate-eks-hubspoke),
with **no database password anywhere in the service**:

- **`orders-api`** (`service/orders-api/src`): a small Go HTTP service. Its only
  database credential is its IAM role: every new connection gets a 15-minute
  RDS IAM auth token, signed with **EKS Pod Identity** credentials.
- **Three bundles** produce everything around it:
  `account-bootstrap` (this project's IAM + state, per account),
  `postgres-db` (RDS PostgreSQL with IAM auth + its login roles) and
  `db-workload` (the service's IAM role, Pod Identity binding and namespace).
- **ArgoCD** on the hubspoke hub deploys the service's kustomize from git
  through one ApplicationSet. The bundles **generate the kustomize components**
  that connect the manifests to the database and identity.
- **MiniStack tests** apply all of it on hubspoke's local `ci-hub` + `ci-dev`
  (real k3s, real Postgres, IAM enforced) and check it end to end, on every PR.

> **Cost:** one RDS instance per environment, sized per
> [Database sizes](#database-sizes): `dev` (`s`, `db.t4g.small`) is roughly
> $25/mo, `prd` (`m`, Multi-AZ `db.m7g.large`) roughly $300/mo, on top of the
> hubspoke clusters. See [Teardown](#teardown).

---

## Layout

```text
service/
  applicationset.yaml           one ApplicationSet: every service/*/kustomize/<env> -> that env's spoke
  orders-api/
    appproject.yaml             AppProject tmdb-orders-api: only namespace orders-api, on spokes
    src/                        Go service + Dockerfile + VERSION
    kustomize/
      base/                     Deployment, Service, ServiceAccount
      dev/  prd/  ci-dev/       overlays: base + the generated components below
    infra/                      generated stacks, one tree per env
      <env>/db/orders/instance/   RDS + overlay/ (kustomize Component: which database)
      <env>/db/orders/users/      Job that creates the rds_iam login role
      <env>/workload/             IAM role, Pod Identity, namespace + overlay/ (image, identity, env)
infra/<env>/bootstrap/          per-account: state bucket, tmdb-deploy role, boundary, access entry
bundles/                        account-bootstrap, postgres-db, db-workload
components/                     what the bundles are made of
_scaffold-*.tm.yml              the hand-written BundleInstances
```

Everything under `infra/` and every `overlay/` directory is **generated**
(`make generate`) and committed; ArgoCD reads the overlays from git.

## How it fits together

```mermaid
flowchart TB
  subgraph tm["terramate generate"]
    SB["_scaffold-account-bootstrap"] --> BB["account-bootstrap"] --> IB["infra/&lt;env&gt;/bootstrap"]
    SD["_scaffold-db-orders"] --> BD["postgres-db"] --> DI["…/db/orders/instance<br/>+ overlay/"] & DU["…/db/orders/users"]
    SW["_scaffold-workload-orders-api"] --> BW["db-workload"] --> W["…/workload<br/>+ overlay/"]
  end
  DI -- "outputs-sharing" --> DU & W
  subgraph git["service/orders-api/kustomize/&lt;env&gt;"]
    K["base + db overlay + workload overlay"]
  end
  DI -. "overlay/" .-> K
  W -. "overlay/" .-> K
  AS["service/applicationset.yaml<br/>(on the hub ArgoCD)"] -- "orders-api-&lt;env&gt;" --> K
  K -- "sync" --> SP["tmhs-eks-&lt;env&gt; spoke"]
```

Run order, from the stack graph:

```text
infra/<env>/bootstrap                                 (admin creds, once per account)
service/orders-api/infra/<env>/db/orders/instance     (as tmdb-deploy)
service/orders-api/infra/<env>/db/orders/users
service/orders-api/infra/<env>/workload
```

ArgoCD then syncs `kustomize/<env>` on its own; it retries until the workload
stack has created the namespace.

### What the bundles generate into kustomize

Values known at generate time become kustomize **Components** in the stacks'
`overlay/` directories, which `kustomize/<env>/kustomization.yaml` includes:

| Component | From | Adds |
|---|---|---|
| `infra/<env>/db/orders/instance/overlay` | `postgres-db` | ConfigMap `db-orders`: `DB_INSTANCE_ID`, `PGDATABASE`, `PGSSLMODE`, `AWS_REGION` |
| `infra/<env>/workload/overlay` | `db-workload` | image pin, ConfigMap `orders-api-identity` (`PGUSER`), `envFrom` both ConfigMaps; on MiniStack also the credentials shim mount |

The RDS hostname is assigned at apply time, so it cannot be in git. The
service resolves it at startup from `DB_INSTANCE_ID` (`rds:DescribeDBInstances`,
allowed on that one instance by its own role).

### The auth path

```mermaid
sequenceDiagram
  participant Pod as orders-api pod<br/>(SA orders-api)
  participant Agent as eks-pod-identity-agent
  participant RDS as RDS PostgreSQL
  Pod->>Agent: credentials for my ServiceAccount
  Agent-->>Pod: tmdb-<env>-orders-api role creds
  Pod->>RDS: DescribeDBInstances(tmdb-<env>-orders) -> endpoint
  Pod->>Pod: BuildAuthToken (SigV4, local, 15 min)
  Pod->>RDS: login orders_api, password = token, sslmode=require
  RDS-->>Pod: ok: role allows rds-db:connect on dbuser:<resource-id>/orders_api
```

- `components/pod-identity`: the role (trusted by `pods.eks.amazonaws.com`
  only for this cluster, namespace and ServiceAccount via Pod Identity session
  tags, carrying the `tmdb-pod-boundary`) and the
  `aws_eks_pod_identity_association`. The service namespace is created after
  the association, so no pod is admitted before it can get credentials.
- `components/db-access-policy`: `rds:DescribeDBInstances` on the one
  instance, `rds-db:connect` on exactly `dbuser:<resource-id>/orders_api`.
- `components/db-iam-users`: a Kubernetes Job, itself on Pod Identity, reads
  the RDS-managed master secret and runs `CREATE ROLE orders_api LOGIN; GRANT
  rds_iam`. The master password never enters OpenTofu state or CI.
- The DB security group admits 5432 only from the spoke's cluster security
  group (hubspoke's nodes, and so their pods, carry it).

## Stack ids

Outputs-sharing needs the producer's stack id as `from_stack_id`, and a bundle
can neither set a stack's id nor read a sibling's
([terramate#2366](https://github.com/terramate-io/terramate/issues/2366),
[#2282](https://github.com/terramate-io/terramate/issues/2282)). So ids are
derived from stack paths and written into each `stack.tm.hcl` **before**
`terramate generate` (which mints a UUID only when that file is absent):

| Stack path | Id |
|---|---|
| `/infra/dev/bootstrap` | `dev-bootstrap` |
| `/service/orders-api/infra/dev/db/orders/instance` | `orders-api-dev-db-orders-instance` |
| `/service/orders-api/infra/dev/workload` | `orders-api-dev-workload` |

The rule is `ID_RULES` in `make/stack-ids.conf`; `make/stack-ids.sh` (derive the
stack list from the scaffolds and bundles) and `make/create-stacks.sh`
(`make stacks`, `make check-ids`) are shared verbatim with
[terramate-eks-hubspoke](https://github.com/ImIOImI/terramate-eks-hubspoke).
The bundles rebuild the same string inline for `from_stack_id`;
`make check-ids` (in `make check`, run by CI) fails if a stack id drifts or a
generated `from_stack_id` names no stack. The state key is
`stacks/by-id/<id>/terraform.tfstate`, so changing an id after an apply means
migrating that state.

## Database sizes

`postgres-db` takes a t-shirt `size` (default `s`). The presets are defined
once, in `components/rds-postgres` (`sizes`):

| Size | Instance | Storage (autoscale max) | Multi-AZ | Backups | Perf. Insights | Deletion protection + final snapshot |
|---|---|---|---|---|---|---|
| `xs` | `db.t4g.micro` | 20 GiB (50) | no | 1 day | no | no |
| `s` | `db.t4g.small` | 20 GiB (100) | no | 3 days | no | no |
| `m` | `db.m7g.large` | 100 GiB (500) | yes | 7 days | yes | yes |
| `l` | `db.r7g.xlarge` | 250 GiB (1000) | yes | 14 days | yes | yes |
| `xl` | `db.r7g.4xlarge` | 500 GiB (2000) | yes | 35 days | yes | yes |

Sizes differ per environment in `_scaffold-db-orders.tm.yml`: `ci-dev` is
`xs`, `dev` takes the default `s`, `prd` is `m`. To change one field without
leaving the preset, use `overrides`:

```yaml
environments:
  dev:
    inputs:
      overrides: { instance_class: db.t4g.medium }
```

An unknown size fails `terramate generate` with the list of valid ones. `m`
and up refuse `tofu destroy` until `deletion_protection` is overridden to
`false`, and leave a `<identifier>-final` snapshot.

## ArgoCD: one AppProject per service

Pod Identity binds an IAM role to a namespace + ServiceAccount, so a
service's namespace is its identity boundary. Each service has its own
project, `service/<service>/appproject.yaml` (`tmdb-<service>`), and the
ApplicationSet puts `service/<service>/kustomize/<env>` in `tmdb-<service>`:

| Rule | Why |
|---|---|
| Sources: this repo only | The project can't be used to deploy anything else |
| Destinations: the service's own namespace on any registered spoke, never the hub (`https://kubernetes.default.svc`) | A service's manifests can't run pods as another service's or the db-admin Job's ServiceAccount, or in platform namespaces |
| No cluster-scoped resources | Namespaces come from each service's `infra/<env>/workload` stack, so Argo never creates or deletes one; no CRDs, ClusterRoles or webhooks |
| `ResourceQuota` / `LimitRange` denied | Capacity stays with the platform |

A new service needs its AppProject applied to the hub by the platform; until
then its Applications fail with a missing project and deploy nothing.

## IAM: this project is walled off from hubspoke

Each account has **this project's own** state bucket and deploy role, created
by `account-bootstrap`. Nothing here uses hubspoke's `tmhs-deploy` role or
`tmhs-state-*` bucket; the only coupling is looking up the cluster, VPC and
subnets by name.

| | hubspoke | this project |
|---|---|---|
| State | `tmhs-state-<env>-<acct>` | `tmdb-state-<env>-<acct>` |
| Deploy role | `tmhs-deploy` | `tmdb-deploy` |
| EKS access entry | `tmhs-deploy` | `tmdb-deploy` (its own) |
| Who may deploy | hubspoke's trust list | holders of `tmdb-developer` |

**A developer on this project** gets the `tmdb-developer` managed policy in
each account they work in (e.g. via an SSO permission set; dev and prd for
someone with prod access). It grants exactly `sts:AssumeRole` on
`tmdb-deploy`. As `tmdb-deploy` they can read and change this project's code
paths' state and resources in that environment, and:

- **cannot touch hubspoke's state**: `tmdb-deploy` has explicit **Deny** on
  `tmhs-state-*`, `tmhs-locks-*` and assuming/passing `tmhs-*` roles, so no
  later grant reopens them;
- **cannot mint a stronger pod role**: it may create IAM roles only under
  `tmdb-<env>-*` and only with `tmdb-pod-boundary` (services:
  `rds:DescribeDBInstances` on `tmdb-<env>-*`, `rds-db:connect`) or
  `tmdb-db-admin-boundary` (read this env's RDS master secrets) attached, is
  denied removing or rewriting boundaries, and is denied assuming
  `tmdb-<env>-*` roles itself;
- **cannot read other databases' master secrets**: RDS-managed `rds!db-*`
  secrets are usable only when RDS tagged them as belonging to a
  `tmdb-<env>-*` instance (`aws:rds:primaryDBInstanceArn`);
- **cannot touch other projects' Pod Identity associations**: it creates them
  tagged `Project=terramate-db-workload-identity` and may update, delete or
  untag only those;
- is otherwise scoped by name: RDS `tmdb-<env>-*`, secrets `tmdb-<env>-*`,
  Pod Identity on its spoke only.

`tofu test` (in `make validate`, mocked providers) asserts these policies in
every bootstrap stack. The MiniStack e2e test checks these walls from the developer's side (see
below). `components/account-bootstrap/roles.tm.hcl` is the full policy.

## Prerequisites

- terramate-eks-hubspoke applied for the env (its spoke cluster), and this
  repo's `service/applicationset.yaml` and each `service/<service>/appproject.yaml`
  applied to its hub's ArgoCD
  (`kubectl apply -f service/applicationset.yaml -f service/orders-api/appproject.yaml`):
  the platform's onboarding step.
- The same account ids in `config.tm.hcl` as in hubspoke's.
- Terramate `0.17.x` (CI: `0.17.4`), OpenTofu `1.13.9`, AWS CLI.

## Deploy

### 1. Bootstrap each account (once, admin credentials)

```bash
cd infra/dev/bootstrap && tofu init && tofu apply && cd -
```

State starts local because the bucket does not exist yet. Then flip
`state_backend: s3` in `_scaffold-account-bootstrap.tm.yml`, `make generate`,
and `tofu init -migrate-state` in each bootstrap dir. Attach the
`tmdb-developer` policy (output `developer_policy_arn`) to whoever deploys.

### 2. Everything else (as tmdb-deploy)

```bash
make stacks          # seed derived stack ids; no-op on a clean clone
make generate        # no-op on a clean clone; run after editing scaffolds/bundles
make deploy ENV=dev  # db instance -> db users -> workload; init+apply per stack
```

Your credentials only need `tmdb-developer`: every stack's backend and
providers assume `tmdb-deploy` themselves. ArgoCD then syncs
`service/orders-api/kustomize/dev` from `main`.

### See it work

```bash
kubectl -n orders-api port-forward svc/orders-api 8080:80
curl -XPOST localhost:8080/orders -d '{"item":"widget","quantity":3}'
curl localhost:8080/orders
curl localhost:8080/whoami   # {"db_user":"orders_api","aws_identity":"arn:aws:sts::…:assumed-role/tmdb-dev-orders-api/…"}
```

### Releasing the service

Bump `service/orders-api/src/VERSION` and `image_tag` in
`_scaffold-workload-orders-api.tm.yml` together, `make generate`, merge. The
`image` workflow pushes `ghcr.io/imioimi/terramate-db-workload-identity/orders-api:<VERSION>`
(and refuses to overwrite an existing tag); ArgoCD rolls the new pin out.

## MiniStack tests

```bash
make ci        # ~25 min from cold; needs Docker
make ci-down
```

[`MINISTACK.md`](MINISTACK.md) has the details. In short, on hubspoke's local
`ci-hub` + `ci-dev` with `AUTH=true` (IAM policies, EKS access entries and
`rds-db:connect` enforced), `make/e2e.sh` checks:

1. **The IAM wall**, as `tmdb-deploy`: this project's state is readable;
   hubspoke's state bucket and `tmhs-deploy` are not; an unbounded pod role
   cannot be created.
2. **The GitOps path**: the hub ArgoCD's `orders-api-ci-dev` Application is
   Synced/Healthy; `orders-api` creates and lists orders, logged in as
   `orders_api` through its own role.
3. **The database refuses everything else**: a correctly signed token from an
   identity without `rds-db:connect`, and a plain password.

The `ministack` workflow runs this on every PR.

## Teardown

```bash
terramate run --reverse --tags env-dev --no-tags bootstrap --enable-sharing -- tofu destroy
```

Remove the Application (or the ApplicationSet) first so ArgoCD does not
re-create the Deployment, and destroy this repo's stacks before the hubspoke
clusters. The bootstrap stack goes last, with admin credentials.

`prd` is size `m`, so its database has deletion protection: set
`overrides: { deletion_protection: false }` for `prd`, `make generate` and
apply before destroying. Its final snapshot (`tmdb-prd-orders-final`) stays.

## Production deltas

| Demo | Production |
|---|---|
| `tmdb-deploy` is cluster-admin on the spoke (the stacks create namespaces) | Platform-created namespaces + a namespace-scoped `AmazonEKSAdminPolicy` |
| Trust on `tmdb-deploy` is the account root + `tmdb-developer` | Add a GitHub OIDC role for this repo's CI, also via `tmdb-developer` |
| `rds:*` on `tmdb-<env>-*`, broad `ec2` SG actions | Tag-conditioned (`aws:ResourceTag/Project`) |
| `sslmode=require` | `verify-full` with the RDS CA bundle |

## Caveats

- **Real AWS is not applied from this repo yet.** CI runs generation, `tofu
  validate` on every stack and the full MiniStack apply. Check `engine_version`
  (`17.6`) is offered in your region:
  `aws rds describe-db-engine-versions --engine postgres --engine-version 17.6`.
- **hubspoke resources are looked up by name**: the cluster, and from it the
  VPC, private subnets and cluster security group, so a plan needs the spoke
  to exist. Outputs-sharing is used only inside this repo.
- **MiniStack divergences** (Pod Identity credentials, RDS-managed master
  password) are listed in [`MINISTACK.md`](MINISTACK.md).
