# Shortcuts for every step. Run `make help` to list them.
SHELL := /bin/bash
URL ?=

.PHONY: help setup apis templates test-guard catch-up check-code run redteam deploy url fail-closed clean test lint site

help: ## List the targets
	@grep -E '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[1m%-11s\033[0m %s\n", $$1, $$2}'

setup: ## Step 1: check sign-in, get the starter app into lab/, save lab/.env
	./scripts/00-setup.sh $(PROJECT)

apis: ## Step 2: turn on the APIs
	./scripts/01-enable-apis.sh

templates: ## Fast lane for steps 3-4: create the SDP and Model Armor templates
	./scripts/02-templates.sh

test-guard: ## Step 5: ask Model Armor directly, before any code
	./scripts/03-test-guard.sh

catch-up: ## Behind? Does step 6 for you (SDK, safety_util.py, the Tasks)
	./scripts/catch-up.sh

check-code: ## Done-when check for step 6
	./scripts/04-check-code.sh

run: ## Step 7: run all five services in Cloud Shell (Ctrl+C to stop)
	cd lab && ./run_local.sh

redteam: ## Step 8: send the six red-team topics (URL=... for the deployed app)
	@python3 tools/redteam.py "$(URL)"

deploy: ## Step 9: ship everything to Cloud Run
	./scripts/06-deploy.sh

url: ## Print the deployed app's URL
	@gcloud run services describe course-creator-prod-ready-3 --region us-central1 --format='value(status.url)'

fail-closed: ## Bonus: make the guard fail closed
	python3 tools/apply_snippets.py lab --fail-closed

clean: ## Delete the services and templates
	./scripts/99-cleanup.sh

test: ## Offline tests (fake Model Armor and fake gcloud, no cloud calls)
	uv run --project lab/app --with pytest==8.3.5 --with markdown==3.7 python -m pytest -q tests

lint: ## ShellCheck the scripts
	shellcheck -x scripts/*.sh

site: ## Rebuild docs/index.html from codelab/codelab.md
	uv run --with markdown==3.7 python tools/build_site.py
