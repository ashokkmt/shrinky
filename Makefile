.PHONY: help setup update devices run internal profiling apk aab release test benchmark stress soak dataset logs logs-clear clean-flutter clean-rust clean-build clean-logs clean clean-all rebuild 

# Help text extractor
help:
	@echo "\033[1m\033[36mShrinky Makefile\033[0m"
	@echo "The single operational entry point for the project."
	@echo ""
	@echo "\033[1mUsage:\033[0m"
	@echo "  make <target> [DEVICE=<device-id>]"
	@echo ""
	@echo "\033[1mExamples:\033[0m"
	@echo "  make run                         # Run on default device"
	@echo "  make run DEVICE=emulator-5554    # Run on specific emulator"
	@echo "  make release                     # Build production APK and AAB"
	@echo ""
	@awk '/^# -+$$/ { getline; if (/^# /) { section=substr($$0, 3); getline; if (/^# -+$$/) { printf "\n\033[1m%s\033[0m\n", section; } } next; } /^[a-zA-Z_-]+:.*?##/ { split($$0, a, ":.*?## "); printf "  \033[36m%-20s\033[0m %s\n", a[1], a[2]; }' $(MAKEFILE_LIST)
	@echo ""

# ---------------------------------------------------------
# Device Management
# ---------------------------------------------------------
devices: ## List available Flutter devices
	flutter devices

# ---------------------------------------------------------
# Setup & Dependencies
# ---------------------------------------------------------
setup: ## Install project dependencies (Flutter & Rust) and generate FFI code
	flutter pub get
	cd rust && cargo fetch
	flutter_rust_bridge_codegen generate

update: ## Update Flutter and Rust dependencies to latest compatible versions
	flutter pub upgrade
	cd rust && cargo update

# ---------------------------------------------------------
# Development & Execution
# ---------------------------------------------------------
run: ## Run daily development with hot-reload
	flutter run $(if $(DEVICE),-d $(DEVICE))

internal: ## Run the app with telemetry and diagnostics enabled
	flutter run --debug --dart-define=TELEMETRY_MODE=internal $(if $(DEVICE),-d $(DEVICE))

profiling: ## Run the app in profile mode with telemetry enabled
	flutter run --profile --dart-define=TELEMETRY_MODE=profiling $(if $(DEVICE),-d $(DEVICE))

# ---------------------------------------------------------
# Build
# ---------------------------------------------------------
apk: ## Build Release APK
	flutter build apk --release

aab: ## Build Release Android App Bundle
	flutter build appbundle --release

release: apk aab ## Build all release targets (APK and AAB)

# ---------------------------------------------------------
# Testing
# ---------------------------------------------------------
test: ## Run unit tests
	flutter test

# integration-test: ## Run integration tests
# 	flutter test integration_test

benchmark: ## Run the full benchmark suite (Core + Stress + Soak)
	dart run scripts/adb_benchmark_runner.dart --stress --soak

stress: ## Run the edit-chain and undo/redo stress tests
	dart run scripts/adb_benchmark_runner.dart --stress

soak: ## Run the long-session soak tests (5+ minutes)
	dart run scripts/adb_benchmark_runner.dart --soak

# ---------------------------------------------------------
# Tooling
# ---------------------------------------------------------
dataset: ## Generate the dataset required for benchmarking
	dart run scripts/generate_dataset.dart

logs: ## Pull telemetry logs from the connected device
	./scripts/pull_logs.sh

logs-clear: ## Clear all telemetry logs on the connected device
	adb shell rm -rf /sdcard/Android/data/com.shrinky.app/files/perf_logs/*
	adb shell rm -rf /data/data/com.shrinky.app/app_flutter/perf_logs/*

# ---------------------------------------------------------
# Cleaning
# ---------------------------------------------------------
clean-flutter: ## Clean Flutter build artifacts
	flutter clean

clean-rust: ## Clean Rust build artifacts
	cd rust && cargo clean

clean-build: ## Remove the build/ and .dart_tool/ directories directly
	rm -rf build/
	rm -rf .dart_tool/
	rm -rf .flutter-plugins
	rm -rf .flutter-plugins-dependencies

clean-logs: ## Remove pulled logs from the local machine
	rm -rf logs/*.jsonl

clean: clean-flutter clean-build clean-logs ## Clean common artifacts

clean-all: clean clean-rust ## Clean all artifacts (including Rust)

rebuild: clean-all setup ## Clean everything and regenerate dependencies
