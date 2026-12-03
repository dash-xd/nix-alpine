#!/bin/sh
set -eu
flake=$1
metadata=$(realpath "$2")
case "$flake" in path:*) source=${flake#path:} ;; *) source=$flake ;; esac
test -d "$source" || { echo 'LOCK_SOURCE: expected staged local flake' >&2; exit 2; }
source=$(realpath "$source")
test -f "$source/flake.nix" || { echo 'LOCK_SOURCE: missing flake.nix' >&2; exit 2; }
# Nix performs structural JSON comparison without another toolbox dependency.
expr='let m = builtins.fromJSON (builtins.readFile (builtins.getEnv "LOCK_METADATA")); l = builtins.getEnv "LOCK_FILE"; g = m.locks; in if builtins.pathExists l then g == builtins.fromJSON (builtins.readFile l) else builtins.attrNames g.nodes == [ g.root ] && (g.nodes.${g.root}.inputs or {}) == {}'
result=$(LOCK_METADATA="$metadata" LOCK_FILE="$source/flake.lock" nix --extra-experimental-features nix-command eval --impure --json --expr "$expr") || { echo 'LOCK_VALIDATION: invalid metadata or lock' >&2; exit 2; }
test "$result" = true || { echo 'LOCK_MISMATCH: resolved dependency graph differs from committed lock' >&2; exit 3; }
