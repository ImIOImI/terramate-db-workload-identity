.PHONY: generate check validate fmt test deploy ci ci-up ci-spoke ci-bootstrap ci-image ci-deploy ci-test ci-down

generate: ## generate stacks, pin derived stack ids, materialise sharing variables
	terramate generate
	./make/seed-ids.sh
	terramate generate

check: ## CI: generated code and stack ids are up to date
	terramate generate
	./make/seed-ids.sh --check
	git diff --exit-code

validate: ## offline tofu validate of every stack
	terramate run -- tofu init -backend=false -input=false
	terramate run -- tofu validate

fmt:
	tofu fmt -recursive
	terramate fmt

test: ## app unit tests
	cd app && go vet ./... && go test ./...

deploy: ## make deploy ENV=dev  (bootstrap applied first; see README)
	$(if $(ENV),,$(error usage: make deploy ENV=<dev|prd>))
	terramate script run --tags env-$(ENV) --no-tags bootstrap deploy

# ── MiniStack: the whole thing on hubspoke's local ci-dev spoke ─────────────
HUBSPOKE_REPO ?= https://github.com/ImIOImI/terramate-eks-hubspoke.git
HUBSPOKE_REF  ?= ffd962c764a1503f0e3ef2d05b52197b91d697c8
export MINISTACK_IMAGE ?= ministackorg/ministack:1.6.1

ci: ci-up ci-spoke ci-bootstrap ci-image ci-deploy ci-test ## everything, from cold (~15 min)

ci-up: ## MiniStack with AUTH=true (IAM policies enforced)
	./make/ci-up.sh

ci-spoke: ## hubspoke's ci-dev spoke (network, k3s cluster, nodes) from a pinned checkout in .hubspoke/
	./make/ci-spoke.sh "$(HUBSPOKE_REPO)" "$(HUBSPOKE_REF)"

# Local-only targets skip Terramate's git safeguards: a PR checkout is a merge
# commit, and nothing here touches real environments.
ci-bootstrap ci-deploy: export TM_DISABLE_SAFEGUARDS = git

ci-bootstrap: ## this project's IAM + state bucket in the ci-dev account
	terramate script run --tags env-ci-dev:bootstrap deploy

ci-image: ## build app/ and load it straight into the ci-dev k3s
	./make/ci-image.sh

ci-deploy: ## db + workload stacks, as tmdb-deploy
	TF_VAR_ministack_internal_endpoint="$$(./make/ministack-endpoint.sh)" \
	  terramate script run --tags env-ci-dev --no-tags bootstrap deploy

ci-test: ## end-to-end checks (make/e2e.sh)
	./make/e2e.sh

ci-down:
	docker rm -f $$(docker ps -aq --filter "name=ministack") 2>/dev/null || true
	rm -rf .hubspoke/.ministack
	find stacks/ci-dev -name 'terraform.tfstate*' -delete
