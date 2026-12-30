SHELL := /bin/bash
.NOTPARALLEL:
.PHONY: build run stop reset generate runtime bench core-test integration-test test lint package check-package verify dmg
.PHONY: lint-release check-release development check-development-team check-local-signing notarize finder-tools
.PHONY: archive check-archive-request tiny-runtime

PROJECT := TalkDirtyToMe.xcodeproj
export DISTRIBUTION ?= preview
LOCK := $(PROJECT)/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
PRODUCTS := .build/Xcode/Build/Products/Release
NAME := Talk Dirty to Me
BUILT := $(PRODUCTS)/$(NAME).app
APP := dist/$(NAME).app
ZIP := dist/$(NAME).zip
ARCHIVE = dist/TalkDirtyToMe-$(RELEASE_VERSION)-$(RELEASE_BUILD).xcarchive
DRIVER = $(if $(AXBUILD),"$(AXBUILD)")
RUNTIME := .build/GigaAMRuntime
TINY := .build/TinyASRRuntime
# Review the project-local CMake tool monthly alongside the decoder.
CMAKE = UV_CACHE_DIR="$(CURDIR)/.build/tool-cache" uvx --no-python-downloads --from cmake==3.31.6 cmake
FINDER = UV_CACHE_DIR="$(CURDIR)/.build/tool-cache" UV_PROJECT_ENVIRONMENT="$(CURDIR)/.build/FinderTools" \
	uv run --no-python-downloads --locked --project scripts/finder
XCODE = $(DRIVER) xcodebuild -project $(PROJECT) -derivedDataPath .build/Xcode \
	-configuration Release -destination 'platform=macOS,arch=arm64' -disableAutomaticPackageResolution

ifneq ($(strip $(AXBUILD)),)
define check_build
	@set -euo pipefail; \
	if pgrep -lx xcodebuild; then \
		echo 'An Xcode build is already running. Retry after it finishes.' >&2; exit 1; \
	else rc=$$?; [[ $$rc = 1 ]] || exit "$$rc"; fi
endef
else
check_build :=
endif

define verify_signature
	codesign --verify --deep --strict "$(1)"
	@source scripts/dmg.sh; check_updater_layout "$(1)"
	xcrun lipo -verify_arch arm64 "$(1)/Contents/MacOS/$(NAME)"
	test -s "$(1)/Contents/Resources/mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib"
	@set -euo pipefail; \
	mode=$$(plutil -convert xml1 -o - "$(1)/Contents/Info.plist" | \
		xmllint --xpath 'count(/plist/dict/key[.="LSUIElement" or .="LSBackgroundOnly"])' -); \
	[[ "$$mode" == 0 ]] || { echo "App must support the Dock and Command-Tab" >&2; exit 1; }
	test ! -e "$(1)/Contents/Frameworks/CTranscribe.framework"
	cmp Sources/DictationKit/Models.json "$(1)/Contents/Resources/DictationKit_DictationKit.bundle/Contents/Resources/Models.json"
	cmp Resources/Transcribe-Licenses.txt "$(1)/Contents/Resources/Transcribe-Licenses.txt"
	cmp Resources/TinyASR-Licenses.txt "$(1)/Contents/Resources/TinyASR-Licenses.txt"
	@set -euo pipefail; \
	for symbol in transcribe_run tinyasr_file_new tinylid_detect; do \
		xcrun nm -gU "$(1)/Contents/MacOS/$(NAME)" | grep -E " T _$${symbol}$$" >/dev/null || \
			{ echo "Missing statically linked $$symbol" >&2; exit 1; }; \
	done
	@set -euo pipefail; \
	codesign --display --entitlements - --xml "$(1)" | plutil -convert xml1 -o - - | \
		cmp - <(plutil -convert xml1 -o - Resources/Dictation.entitlements) || \
		{ echo "Signed entitlements differ from Resources/Dictation.entitlements" >&2; exit 1; }
endef

build: generate
	$(check_build)
	$(XCODE) -scheme TalkDirtyToMe $(if $(RELEASE_VERSION),MARKETING_VERSION="$(RELEASE_VERSION)" CURRENT_PROJECT_VERSION="$(RELEASE_BUILD)") build
	cmp Dependencies.resolved "$(LOCK)"
	$(call verify_signature,$(BUILT))

tiny-runtime:
	$(CMAKE) -S Native/TinyASRRuntime -B $(TINY) -G 'Unix Makefiles'
	$(CMAKE) --build $(TINY) --target tinyasr

runtime: tiny-runtime
	$(CMAKE) -S Native/GigaAMRuntime -B $(RUNTIME) -G 'Unix Makefiles' \
		-DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0
	$(CMAKE) --build $(RUNTIME) --target transcribe --parallel 8

generate: runtime
	@case "$${DISTRIBUTION}" in \
		preview) xcodegen generate --spec project.yml ;; \
		stable) xcodegen generate --spec project-stable.yml ;; \
		*) echo 'Choose preview or stable for DISTRIBUTION.' >&2; exit 1 ;; \
	esac
	mkdir -p "$(dir $(LOCK))"
	cp Dependencies.resolved "$(LOCK)"

run: build
	open "$(BUILT)"

stop:
	@xcrun swift -e 'import AppKit; let paths = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $$0).standardizedFileURL.path }; for id in ["com.gamov.TalkDirtyToMe", "io.gamov.TalkDirtyToMe"] { for app in NSRunningApplication.runningApplications(withBundleIdentifier: id) where paths.contains(app.bundleURL?.standardizedFileURL.path ?? "") { guard app.terminate() else { exit(1) } } }' "$(BUILT)" "$(APP)"

reset: stop generate
	$(check_build)
	$(XCODE) -scheme TalkDirtyToMe clean

bench: generate
	$(check_build)
	$(XCODE) -scheme DictationBench build
	cmp Dependencies.resolved "$(LOCK)"
	test -x "$(PRODUCTS)/DictationBench"

core-test:
	$(check_build)
	@set -euo pipefail; \
	mkdir -p .build/Checks; results=$$(mktemp -d .build/Checks/Core.XXXXXXXX); \
	$(DRIVER) swift test -Xswiftc -warnings-as-errors --xunit-output "$$results/core.xml"; \
	report="$$results/core-swift-testing.xml"; \
	if [[ ! -s "$$report" ]]; then report="$$results/core.xml"; fi; \
	count=$$(xmllint --xpath 'count(//testcase)' "$$report"); \
	skipped=$$(xmllint --xpath 'count(//testcase/skipped)' "$$report"); \
	[[ "$$count" -gt 0 && "$$skipped" -eq 0 ]] || { echo 'Empty or skipped core tests.' >&2; exit 1; }; \
	printf 'Core tests passed: %s\n' "$$count"

integration-test: generate
	$(check_build)
	@set -euo pipefail; \
	mkdir -p .build/Checks; results=$$(mktemp -d .build/Checks/Native.XXXXXXXX); \
	$(XCODE) -scheme DictationIntegration -resultBundlePath "$$results/tests.xcresult" test; \
	xcrun xcresulttool get test-results summary --path "$$results/tests.xcresult" > "$$results/summary.json"; \
	count=$$(plutil -extract passedTests raw "$$results/summary.json"); \
	skipped=$$(plutil -extract skippedTests raw "$$results/summary.json"); \
	[[ "$$count" -gt 0 && "$$skipped" -eq 0 ]] || { echo 'Empty or skipped native tests.' >&2; exit 1; }; \
	printf 'Native tests passed: %s\n' "$$count"

test: core-test integration-test

lint:
	xcrun swift-format lint --strict --recursive Package.swift Sources Tests
	swiftlint lint --strict --quiet Package.swift Sources Tests

define package_app
	@set -euo pipefail; \
	mkdir -p dist; stage=$$(mktemp -d dist/Bundle.XXXXXXXX); \
	ditto -c -k --sequesterRsrc --keepParent "$(BUILT)" "$$stage/$(NAME).zip"; \
	ditto -x -k "$$stage/$(NAME).zip" "$$stage"; \
	codesign --verify --deep --strict "$$stage/$(NAME).app"; \
	xcrun swift -e 'import Foundation; let fm = FileManager.default; let src = URL(fileURLWithPath: CommandLine.arguments[1]); let dest = URL(fileURLWithPath: CommandLine.arguments[2]); if fm.fileExists(atPath: dest.path) { _ = try fm.replaceItemAt(dest, withItemAt: src) } else { try fm.moveItem(at: src, to: dest) }' "$$stage/$(NAME).app" "$(APP)"; \
	mv -f "$$stage/$(NAME).zip" "$(ZIP)"; \
	rmdir "$$stage"
	$(call verify_signature,$(APP))
endef

package: build
	$(package_app)

check-development-team:
	@source scripts/release-lib.sh; require_team "$${APPLE_TEAM_ID-}"

development: XCODE += DICTATION_TEAM="$${APPLE_TEAM_ID}" DICTATION_IDENTITY="Apple Development"
development: check-development-team build
	@source scripts/dmg.sh; verify_development "$(BUILT)" "$${APPLE_TEAM_ID}"
	$(package_app)

check-package:
	$(call verify_signature,$(APP))

dmg: package
	scripts/dmg.sh preview "$(APP)" dist

check-archive-request:
	@source scripts/release-lib.sh; require_version "$${RELEASE_VERSION-}"; require_build "$${RELEASE_BUILD-}"

archive: override DISTRIBUTION := stable
archive: check-archive-request generate
	$(check_build)
	$(XCODE) -scheme TalkDirtyToMe -archivePath "$(ARCHIVE)" ARCHS=arm64 STRIP_STYLE=non-global \
		MARKETING_VERSION="$(RELEASE_VERSION)" CURRENT_PROJECT_VERSION="$(RELEASE_BUILD)" archive
	cmp Dependencies.resolved "$(LOCK)"
	@source scripts/dmg.sh; check_app "$(ARCHIVE)/Products/Applications/$(NAME).app" "$(RELEASE_VERSION)" "$(RELEASE_BUILD)" ''

check-local-signing:
	@scripts/notarize-local.sh check

finder-tools:
	UV_CACHE_DIR="$(CURDIR)/.build/tool-cache" UV_PROJECT_ENVIRONMENT="$(CURDIR)/.build/FinderTools" \
		uv sync --no-python-downloads --locked --no-dev --project scripts/finder

notarize: override DISTRIBUTION := stable
notarize: check-local-signing verify check-package check-release
	@scripts/notarize-local.sh sign "$(ZIP)" "dist/notarized/$${RELEASE_VERSION}-$${RELEASE_BUILD}"

lint-release:
	xcrun swift-format lint --strict --recursive scripts
	swiftlint lint --quiet --strict scripts
	$(FINDER) ruff format --check scripts/finder
	$(FINDER) ruff check scripts/finder
	$(FINDER) pyright --project scripts/finder --pythonpath "$(CURDIR)/.build/FinderTools/bin/python"
	shfmt -d -i 4 -ci -bn scripts
	shellcheck -x scripts/*.sh scripts/tests/*.sh
	actionlint -config-file .github/actionlint.yaml .github/workflows/*.yml

check-release: lint-release dmg
	scripts/run-tests.sh

verify: lint test bench package
