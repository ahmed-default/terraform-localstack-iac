SHELL := /usr/bin/env bash
ENV ?= dev
TFVARS ?= $(ENV).tfvars
TF ?= terraform
LOCALSTACK_URL ?= http://localhost:4566

.DEFAULT_GOAL := help
.PHONY: help up wait down init workspace fmt validate scan plan apply destroy teardown

help: ## show this help
	@grep -hE '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-10s %s\n", $$1, $$2}'

up: ## start LocalStack in the background and wait for it
	docker compose up -d
	$(MAKE) --no-print-directory wait

wait: ## block until the LocalStack health endpoint answers
	@printf 'waiting for LocalStack at $(LOCALSTACK_URL)'
	@for i in $$(seq 1 60); do \
		if curl -sf $(LOCALSTACK_URL)/_localstack/health >/dev/null; then echo ' ready'; exit 0; fi; \
		printf '.'; sleep 2; \
	done; echo ' timed out after 120s'; exit 1

down: ## stop LocalStack and delete its data volume
	docker compose down -v

init: ## download providers and initialise the working directory
	$(TF) init

workspace: init ## select, or create, the workspace named after ENV
	@$(TF) workspace select $(ENV) 2>/dev/null || $(TF) workspace new $(ENV)

fmt: ## rewrite files into canonical formatting
	$(TF) fmt -recursive

validate: init ## check formatting and validate the configuration
	$(TF) fmt -check -recursive
	$(TF) validate

scan: ## run checkov over the Terraform code
	checkov --directory . --framework terraform --compact

plan: workspace ## plan for ENV=dev|prod (default dev)
	$(TF) plan -var-file=$(TFVARS) -out=$(ENV).tfplan

apply: plan ## apply the plan written by the previous target
	$(TF) apply -auto-approve $(ENV).tfplan

destroy: workspace ## destroy everything Terraform created for ENV
	$(TF) destroy -auto-approve -var-file=$(TFVARS)

teardown: destroy down ## destroy the stack, then remove the LocalStack container
	@echo "stack destroyed and LocalStack removed"
