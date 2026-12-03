SHELL := /bin/sh
.DEFAULT_GOAL := help

COMPOSITION_FLAKE ?= .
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
	@$(NIX) build $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-manifest" --out-link "$(MANIFEST).store"
	@cp -L "$(MANIFEST).store" "$(MANIFEST)"
	@rm -f "$(MANIFEST).store"
	@echo "COMPOSITION_MANIFEST=$(MANIFEST)"

compose-build: compose-manifest
	@$(NIX) build $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-all" --no-link
	@echo 'COMPOSITION_BUILD=passed'

compose-export: compose-build
	@mkdir -p "$(ARTIFACT_ROOT)/archives"
	@$(NIX) build $(NIX_FEATURE_ARGS) $(NIX_ARGS) "$(COMPOSITION_FLAKE)#$(PROFILE)-oci" --out-link "$(ARTIFACT_ROOT)/profile-oci"
	@test -e "$(ARTIFACT_ROOT)/profile-oci"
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
