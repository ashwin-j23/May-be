.PHONY: help test test-unit test-widget test-integration coverage lint format analyze build-apk build-ipa clean

help:
	@echo "SoundBridge - Available commands:"
	@echo "  make test           - Run all tests"
	@echo "  make test-unit      - Run unit tests"
	@echo "  make test-widget    - Run widget tests"
	@echo "  make test-integration - Run integration tests"
	@echo "  make coverage       - Run tests with coverage report"
	@echo "  make lint           - Run linter"
	@echo "  make format         - Format code"
	@echo "  make analyze        - Analyze code"
	@echo "  make build-apk      - Build release APK"
	@echo "  make build-ipa      - Build release IPA"
	@echo "  make clean          - Clean build artifacts"

test:
	flutter test

test-unit:
	flutter test test/unit/

test-widget:
	flutter test test/widget/

test-integration:
	flutter test test/integration/

coverage:
	flutter test --coverage
	genhtml coverage/lcov.info -o coverage/html --prefix $$(pwd)
	lcov --summary coverage/lcov.info

lint:
	dart analyze lib/ test/

format:
	dart format --set-exit-if-changed lib/ test/

analyze:
	flutter analyze lib/ test/

build-apk:
	flutter build apk --release

build-ipa:
	flutter build ipa --export-options-plist=ios/ExportOptions.plist --no-codesign

clean:
	flutter clean
	rm -rf coverage/
	rm -rf .dart_tool/
	rm -rf build/
