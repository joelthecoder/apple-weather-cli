SWIFT := mise exec -- swift
CHERRI ?= cherri
INSTALL_DIR ?= $(HOME)/.local/bin
BIN := .build/release/apple-weather
RESOURCE_BUNDLE := .build/release/apple-weather-cli_WeatherCLI.bundle
INSTALLED_RESOURCE_BUNDLE := $(INSTALL_DIR)/apple-weather-cli_WeatherCLI.bundle

AUTOMATOR_DIR ?= $(HOME)/Library/Services
.DEFAULT_GOAL := help

.PHONY: all build check format help install install-automator lint resolve shortcut test uninstall

help: ## Show available make targets
	@sh ./scripts/make-help.sh $(MAKEFILE_LIST)

all: check build ## Check and build everything

resolve: ## Resolve Swift package dependencies
	$(SWIFT) package resolve

build: ## Build an optimized apple-weather binary
	$(SWIFT) build -c release

shortcut: ## Rebuild and sign the bridge (requires Cherri)
	$(CHERRI) Shortcuts/AppleWeatherCLI.cherri --share=anyone --derive-uuids
	install -m 644 "Shortcuts/AppleWeatherCLI.shortcut" "Sources/WeatherCLI/Resources/AppleWeatherCLI.shortcut"
	rm -f "Shortcuts/AppleWeatherCLI.plist" "Shortcuts/AppleWeatherCLI_processed.cherri" "Shortcuts/AppleWeatherCLI.shortcut"

check: lint test ## Run every repository check

format: ## Format Swift source files
	$(SWIFT) format --recursive --in-place Sources Tests Package.swift

lint: ## Enforce Swift formatting
	$(SWIFT) format lint --recursive --strict Sources Tests Package.swift

test: ## Run the parallel Swift Testing suite
	$(SWIFT) test --parallel

install: build ## Install apple-weather and its setup resource to ~/.local/bin
	install -d "$(INSTALL_DIR)"
	install -m 755 "$(BIN)" "$(INSTALL_DIR)/apple-weather"
	/usr/bin/ditto "$(RESOURCE_BUNDLE)" "$(INSTALLED_RESOURCE_BUNDLE)"
	@echo "Installed apple-weather to $(INSTALL_DIR)/apple-weather"

install-automator: install ## Install the Show Weather Automator Quick Action
	install -d "$(AUTOMATOR_DIR)"
	/usr/bin/ditto "Integrations/Show Weather.workflow" "$(AUTOMATOR_DIR)/Show Weather.workflow"
	@echo "Installed the Show Weather Quick Action to $(AUTOMATOR_DIR)"

uninstall: ## Uninstall apple-weather (keeps the optional Quick Action)
	rm -f "$(INSTALL_DIR)/apple-weather"
	@if [ -d "$(INSTALLED_RESOURCE_BUNDLE)" ]; then rm -R "$(INSTALLED_RESOURCE_BUNDLE)"; fi
