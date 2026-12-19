# MacStetho: common commands. Run from the repo root, in your own terminal.
# Claude Code does not run `run`: the app reads the real Mac.

.DEFAULT_GOAL := help
.PHONY: help build test lint format personal-data check bundle run clean

# Signing certificate name for `bundle` and `run`. Empty means ad hoc.
SIGN ?=

help: ## List the commands
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  make %-14s %s\n", $$1, $$2}'

build: ## Build all targets (debug)
	swift build

test: ## Run all tests
	swift test

lint: ## Check format and lint (same as the commit check and CI)
	sh scripts/check.sh

format: ## Fix formatting in place
	swift format format --in-place --recursive Package.swift Sources Tests

personal-data: ## Fail if a file holds an email, phone number or home folder path
	sh scripts/personal-data.sh

check: build test lint personal-data ## Everything CI runs: build, tests, lint, personal data

bundle: ## Assemble .build/app/MacStetho.app (SIGN="certificate name" to sign)
	sh scripts/bundle.sh $(SIGN)

run: bundle ## Build the app and open it (reads your real Mac)
	open .build/app/MacStetho.app

clean: ## Remove build output
	rm -rf .build
