SWIFT := mise exec -- swift
INSTALL_DIR ?= $(HOME)/.local/bin
BIN := .build/release/weather
RESOURCE_BUNDLE := .build/release/apple-weather-cli_WeatherCLI.bundle
INSTALLED_RESOURCE_BUNDLE := $(INSTALL_DIR)/apple-weather-cli_WeatherCLI.bundle

AUTOMATOR_DIR ?= $(HOME)/Library/Services
.DEFAULT_GOAL := help

.PHONY: all build check format help install install-automator lint resolve test uninstall

help: ## Show available make targets
	@sh ./scripts/make-help.sh $(MAKEFILE_LIST)

all: check build ## Check and build everything

resolve: ## Resolve Swift package dependencies
	$(SWIFT) package resolve

build: ## Build an optimized weather binary
	$(SWIFT) build -c release

check: lint test ## Run every repository check

format: ## Format Swift source files
	$(SWIFT) format --recursive --in-place Sources Tests Package.swift

lint: ## Enforce Swift formatting
	$(SWIFT) format lint --recursive --strict Sources Tests Package.swift

test: ## Run the parallel Swift Testing suite
	$(SWIFT) test --parallel

install: build ## Install weather and its setup resource to ~/.local/bin
	install -d "$(INSTALL_DIR)"
	install -m 755 "$(BIN)" "$(INSTALL_DIR)/weather"
	/usr/bin/ditto "$(RESOURCE_BUNDLE)" "$(INSTALLED_RESOURCE_BUNDLE)"
	@echo "Installed weather to $(INSTALL_DIR)/weather"

install-automator: install ## Install the Show Weather Automator Quick Action
	/usr/bin/ditto "Integrations/Show Weather.workflow" "$(AUTOMATOR_DIR)/Show Weather.workflow"
	@echo "Installed the Show Weather Quick Action to $(AUTOMATOR_DIR)"

uninstall: ## Uninstall weather (keeps the optional Quick Action)
	rm -f "$(INSTALL_DIR)/weather"
	rm -R "$(INSTALLED_RESOURCE_BUNDLE)"
