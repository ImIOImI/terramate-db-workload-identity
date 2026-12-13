.PHONY: stacks check-ids generate check validate fmt test deploy ci ci-up ci-spoke ci-bootstrap ci-image ci-deploy ci-argo ci-test ci-down

stacks: ## seed each stack.tm.hcl with its derived id (run before first generate)
	./make/create-stacks.sh

check-ids: ## fail if a stack id drifted from its derived value or a from_stack_id dangles
	./make/create-stacks.sh --check

generate: ## two passes: stacks + sharing inputs, then the sharing .tf they need
	terramate generate
	terramate generate

check: check-ids generate ## CI: stack ids and generated code are up to date
	git diff --exit-code

validate: ## offline tofu validate + tofu test (mocked providers) of every stack
	terramate run -- tofu init -backend=false -input=false
	terramate run -- tofu validate
	terramate run -- tofu test

fmt:
	tofu fmt -recursive
	terramate fmt

test: ## app unit tests
	cd service/orders-api/src && go vet ./... && go test ./...

deploy: ## make deploy ENV=dev  (bootstrap applied first; see README)
	$(if $(ENV),,$(error usage: make deploy ENV=<dev|prd>))
	terramate script run --tags env-$(ENV) --no-tags bootstrap deploy

# ── MiniStack: the whole thing on hubspoke's local ci-dev spoke ─────────────
HUBSPOKE_REPO ?= https://github.com/ImIOImI/terramate-eks-hubspoke.git
HUBSPOKE_REF  ?= 5e39fdb455bdc8a7c1efa9eb90f266a3dbb3ddae
export MINISTACK_IMAGE ?= ministackorg/ministack:1.6.1

ci: ci-up ci-spoke ci-bootstrap ci-image ci-deploy ci-argo ci-test ## everything, from cold (~25 min)

ci-up: ## MiniStack with AUTH=true (IAM policies enforced)
	./make/ci-up.sh

ci-spoke: ## hubspoke's ci-hub (ArgoCD) + ci-dev spoke, from a pinned checkout in .hubspoke/
	./make/ci-spoke.sh "$(HUBSPOKE_REPO)" "$(HUBSPOKE_REF)"

# Local-only targets skip Terramate's git safeguards: a PR checkout is a merge
# commit, the pinned hubspoke checkout is behind its main by design, and
# nothing here touches real environments.
ci-spoke ci-bootstrap ci-deploy: export TM_DISABLE_SAFEGUARDS = git

ci-bootstrap: ## this project's IAM + state bucket in the ci-dev account
	terramate script run --tags env-ci-dev:bootstrap deploy

ci-image: ## build the app into the ci-dev k3s; in-cluster MiniStack Service
	./make/ci-image.sh

ci-deploy: ## db + workload stacks, as tmdb-deploy
	terramate script run --tags env-ci-dev --no-tags bootstrap deploy

ci-argo: ## onboard service/*/appproject.yaml + applicationset.yaml onto the ci-hub ArgoCD (APPSET_REVISION, default: current branch)
	./make/ci-argo.sh

ci-test: ## end-to-end checks (make/e2e.sh)
	./make/e2e.sh

ci-down:
	docker rm -f $$(docker ps -aq --filter "name=ministack") 2>/dev/null || true
	rm -rf .hubspoke/.ministack .ministack
	find infra/ci-dev service/*/infra/ci-dev -name 'terraform.tfstate*' -delete
