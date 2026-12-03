SHELL := /bin/sh
.DEFAULT_GOAL := help

FLAKE ?= .
COMPOSITION_FLAKE ?= $(FLAKE)
OUTPUT ?=
PROFILE ?=
TARGET ?=
ARTIFACT_ROOT ?= .artifacts
MANIFEST ?= $(ARTIFACT_ROOT)/composition-manifest.json
RUNTIME_ENGINE ?= podman
QUALIFY_COREOS ?= 0
NIX ?= nix
NIX_ARGS ?=
NIX_FEATURE_ARGS ?= --extra-experimental-features 'nix-command flakes'
COMPONENT ?=
COMPONENT_FLAKE ?=

.PHONY: help compose-init compose-add compose-profile compose-manifest compose-build compose-export compose-run compose-static compose-qualify

help:
	@printf '%s\n' \
	  'make compose-init COMPOSITION_FLAKE=path/to/flake' \
	  'make compose-add COMPONENT=name COMPONENT_FLAKE=path/to/flake' \
	  'make compose-profile PROFILE=name' \
	  'make compose-manifest COMPOSITION_FLAKE=... PROFILE=profile-name' \
	  'make compose-build COMPOSITION_FLAKE=... PROFILE=profile-name' \
	  'make compose-export COMPOSITION_FLAKE=... PROFILE=profile-name' \
	  'make compose-run MANIFEST=.artifacts/composition-manifest.json' \
	  'make compose-qualify COMPOSITION_FLAKE=... PROFILE=profile-name'

compose-init:
	@test -f "$(COMPOSITION_FLAKE)/flake.nix" || { echo 'COMPOSITION_FLAKE must contain flake.nix' >&2; exit 2; }
	@mkdir -p "$(ARTIFACT_ROOT)"
	@echo 'COMPOSITION_INITIALIZED=passed'

compose-add: compose-init
	@test -n "$(COMPONENT)" -a -n "$(COMPONENT_FLAKE)" || { echo 'COMPONENT and COMPONENT_FLAKE are required' >&2; exit 2; }
	@test -f "$(COMPONENT_FLAKE)/flake.nix" || { echo "component flake not found: $(COMPONENT_FLAKE)" >&2; exit 2; }
	@echo "COMPOSITION_COMPONENT=$(COMPONENT) source=$(COMPONENT_FLAKE)"

compose-profile: compose-init
	@test -n "$(PROFILE)" || { echo 'PROFILE is required' >&2; exit 2; }
	@$(NIX) flake show $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)" --json >/dev/null
	@echo "COMPOSITION_PROFILE=$(PROFILE) declared"

compose-manifest: compose-init
	@test -n "$(PROFILE)" || { echo 'PROFILE is required' >&2; exit 2; }
	@mkdir -p "$(ARTIFACT_ROOT)"
	@$(MAKE) --no-print-directory materialize FLAKE="$(COMPOSITION_FLAKE)" TARGET="$(PROFILE)-manifest" OUTPUT="$(MANIFEST)"
	@echo "COMPOSITION_MANIFEST=$(MANIFEST)"

compose-build: compose-manifest
	@$(NIX) build $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-all" --no-link
	@echo 'COMPOSITION_BUILD=passed'

compose-export: compose-build
	@mkdir -p "$(ARTIFACT_ROOT)/archives"
	@$(MAKE) --no-print-directory materialize FLAKE="$(COMPOSITION_FLAKE)" TARGET="$(PROFILE)-oci" OUTPUT="$(ARTIFACT_ROOT)/profile-oci"
	@echo 'COMPOSITION_EXPORT=passed'

compose-run:
	@test -f "$(MANIFEST)" || { echo "manifest not found: $(MANIFEST)" >&2; exit 2; }
	@test "$(RUNTIME_ENGINE)" = podman || { echo 'only podman is supported by this adapter' >&2; exit 2; }
	@$(NIX) run $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-runtime"
	@echo 'COMPOSITION_RUNTIME=passed manifest=$(MANIFEST) engine=podman'

compose-static: compose-manifest compose-build
	@$(NIX) run $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-static"
	@echo 'COMPOSITION_STATIC=passed'

compose-qualify: compose-manifest compose-build
	@$(NIX) run $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-static"
	@$(NIX) run $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-runtime"
	@if [ "$(QUALIFY_COREOS)" = 1 ]; then $(NIX) run $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-coreos"; fi
	@if [ -n "$(TARGET)" ]; then $(NIX) run $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(TARGET)"; fi
	@echo 'COMPOSITION_QUALIFICATION=passed'

.PHONY: show check build run develop materialize
show:
	@$(NIX) flake show $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(FLAKE)"
check:
	@$(NIX) flake check $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(FLAKE)"
build:
	@$(NIX) build $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(FLAKE)$(if $(TARGET),#$(TARGET))" --no-link
run:
	@$(NIX) run $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(FLAKE)$(if $(TARGET),#$(TARGET))"
develop:
	@$(NIX) develop $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(FLAKE)$(if $(TARGET),#$(TARGET))"
materialize:
	@test -n "$(OUTPUT)" && test -n "$(TARGET)"
	@set -eu; \
	  mkdir -p "$$(dirname "$(OUTPUT)")"; \
	  tmp=$$(mktemp -d "$$(dirname "$(OUTPUT)")/.materialize.XXXXXXXX"); \
	  trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	  $(NIX) build $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(FLAKE)#$(TARGET)" --out-link "$$tmp/result"; \
	  test -e "$$tmp/result"; \
	  cp -RL "$$tmp/result" "$$tmp/export"; \
	  test ! -d "$(OUTPUT)" || test -L "$(OUTPUT)" || { echo 'refusing to overwrite existing directory' >&2; exit 2; }; \
	  mv -fT "$$tmp/export" "$(OUTPUT)"; \
	  test -e "$(OUTPUT)" && test ! -L "$(OUTPUT)"

.PHONY: lock-metadata
lock-metadata:
	@test -n "$(OUTPUT)" || { echo 'OUTPUT is required' >&2; exit 2; }
	@set -eu; mkdir -p "$$(dirname "$(OUTPUT)")"; \
	  tmp=$$(mktemp "$(OUTPUT).XXXXXXXX"); \
	  trap 'rm -f "$$tmp"' EXIT HUP INT TERM; \
	  $(NIX) flake metadata $(NIX_FEATURE_ARGS) $(NIX_ARGS) --json --no-write-lock-file "$(FLAKE)" > "$$tmp" || { rc=$$?; echo "flake metadata failed (exit $$rc)" >&2; exit "$$rc"; }; \
	  test -s "$$tmp" || { echo 'flake metadata returned empty output' >&2; exit 1; }; \
	  chmod 0644 "$$tmp"; mv -fT "$$tmp" "$(OUTPUT)"
