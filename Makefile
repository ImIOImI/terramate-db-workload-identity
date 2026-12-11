.PHONY: generate check validate fmt deploy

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

deploy: ## make deploy ENV=dev  (needs the hubspoke spoke cluster for ENV to exist)
	$(if $(ENV),,$(error usage: make deploy ENV=<dev|prd>))
	terramate script run --tags env-$(ENV) deploy
