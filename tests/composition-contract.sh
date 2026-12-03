#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
test -f "$root/Makefile"
test -f "$root/lib/composition.nix"
grep -q 'COMPOSITION_FLAKE' "$root/Makefile"
grep -q 'mkProfile' "$root/lib/composition.nix"
grep -q 'mkManifest' "$root/lib/composition.nix"
if grep -qE 'logma|skymill|fatline|farcaster|squid' "$root/Makefile"; then
  echo 'domain-specific service name leaked into generic Makefile' >&2
  exit 1
fi
echo COMPOSITION_CONTRACT=passed
