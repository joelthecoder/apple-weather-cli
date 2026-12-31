SWIFT := mise exec -- swift
INSTALL_DIR ?= $(HOME)/.local/bin
BIN := .build/release/apple-weather
LOCATION_BIN := .build/release/apple-weather-location
RESOURCE_BUNDLE := .build/release/apple-weather-cli_WeatherCLI.bundle
INSTALLED_RESOURCE_BUNDLE := $(INSTALL_DIR)/apple-weather-cli_WeatherCLI.bundle
CORE_RESOURCE_BUNDLE := .build/release/apple-weather-cli_WeatherCore.bundle
INSTALLED_CORE_RESOURCE_BUNDLE := $(INSTALL_DIR)/apple-weather-cli_WeatherCore.bundle
LOCATION_APP := $(abspath $(INSTALL_DIR)/../libexec/apple-weather/AppleWeatherLocation.app)
LOCATION_SIGNING_IDENTITY ?= $(shell /usr/bin/security find-identity -v -p codesigning 2>/dev/null | /usr/bin/sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' | /usr/bin/head -1)
LSREGISTER := /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

AUTOMATOR_DIR ?= $(HOME)/Library/Services
.DEFAULT_GOAL := help

.PHONY: all build check format help icons install install-automator lint resolve test uninstall

help: ## Show available make targets
	@sh ./scripts/make-help.sh $(MAKEFILE_LIST)

all: check build ## Check and build everything

resolve: ## Resolve Swift package dependencies
	$(SWIFT) package resolve

build: ## Build an optimized apple-weather binary
	$(SWIFT) build -c release

icons: ## Build the legacy macOS ICNS from the 1024px SVG (requires librsvg)
	sh ./scripts/build-icons.sh

check: lint test ## Run every repository check
	.build/debug/apple-weather schema | cmp - Sources/WeatherCLI/Resources/schema-v4.json
ifeq ($(shell uname -s),Darwin)
	xcrun swiftc -typecheck Sources/WeatherCore/Resources/live-weather.swift
endif

format: ## Format Swift source files
	$(SWIFT) format --recursive --in-place Sources Tests Package.swift

lint: ## Enforce Swift formatting
	$(SWIFT) format lint --recursive --strict Sources Tests Package.swift

test: ## Run the parallel Swift Testing suite
	$(SWIFT) test --parallel --force-resolved-versions

install: build ## Install the CLI, resources, icon, and location helper
	install -d "$(INSTALL_DIR)"
	install -m 755 "$(BIN)" "$(INSTALL_DIR)/apple-weather"
	@if [ -d "$(INSTALLED_RESOURCE_BUNDLE)" ]; then rm -R "$(INSTALLED_RESOURCE_BUNDLE)"; fi
	@if [ -d "$(INSTALLED_CORE_RESOURCE_BUNDLE)" ]; then rm -R "$(INSTALLED_CORE_RESOURCE_BUNDLE)"; fi
	/usr/bin/ditto "$(RESOURCE_BUNDLE)" "$(INSTALLED_RESOURCE_BUNDLE)"
	/usr/bin/ditto "$(CORE_RESOURCE_BUNDLE)" "$(INSTALLED_CORE_RESOURCE_BUNDLE)"
	install -d "$(LOCATION_APP)/Contents/MacOS"
	install -m 644 "Integrations/AppleWeatherLocation.app/Contents/Info.plist" "$(LOCATION_APP)/Contents/Info.plist"
	install -m 755 "$(LOCATION_BIN)" "$(LOCATION_APP)/Contents/MacOS/apple-weather-location"
	install -d "$(LOCATION_APP)/Contents/Resources"
	install -m 644 "Assets/apple-weather.icns" "$(LOCATION_APP)/Contents/Resources/apple-weather.icns"
	@if [ -n "$(LOCATION_SIGNING_IDENTITY)" ]; then \
		/usr/bin/codesign --force --sign "$(LOCATION_SIGNING_IDENTITY)" "$(LOCATION_APP)"; \
	else \
		/usr/bin/codesign --force --sign - "$(LOCATION_APP)"; \
	fi
	@"$(LSREGISTER)" -f "$(LOCATION_APP)"
	@echo "Installed apple-weather to $(INSTALL_DIR)/apple-weather"

install-automator: install ## Install the Show Weather Automator Quick Action
	install -d "$(AUTOMATOR_DIR)"
	/usr/bin/ditto "Integrations/Show Weather.workflow" "$(AUTOMATOR_DIR)/Show Weather.workflow"
	@echo "Installed the Show Weather Quick Action to $(AUTOMATOR_DIR)"

uninstall: ## Uninstall apple-weather (keeps the optional Quick Action)
	rm -f "$(INSTALL_DIR)/apple-weather"
	@if [ -d "$(INSTALLED_RESOURCE_BUNDLE)" ]; then rm -R "$(INSTALLED_RESOURCE_BUNDLE)"; fi
	@if [ -d "$(INSTALLED_CORE_RESOURCE_BUNDLE)" ]; then rm -R "$(INSTALLED_CORE_RESOURCE_BUNDLE)"; fi
	@if [ -d "$(LOCATION_APP)" ]; then rm -R "$(LOCATION_APP)"; fi
