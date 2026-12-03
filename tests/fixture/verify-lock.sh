#!/bin/sh
set -eu

checkout=$1
evidence=$2
mkdir -p "$evidence"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/tests"
cp -R "$checkout/lib" "$scratch/lib"
cp -R "$checkout/tests/fixture" "$scratch/tests/fixture"
fixture="$scratch/tests/fixture"
make -C "$checkout" lock-metadata FLAKE="path:$fixture" OUTPUT="$scratch/positive.json" NIX_ARGS=--no-update-lock-file
sed -i 's@github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c@github:NixOS/nixpkgs/nixos-unstable@' "$fixture/flake.nix"
if make -C "$checkout" lock-metadata FLAKE="path:$fixture" OUTPUT="$scratch/negative.json" NIX_ARGS=--no-update-lock-file >"$evidence/lock-mismatch.log" 2>&1; then
    echo 'Inconsistent dependency lock accepted' >&2
    exit 1
fi
test ! -e "$scratch/negative.json"
grep -Ei 'lock file.*(change|update)|lockfile.*(change|update)' "$evidence/lock-mismatch.log"
printf '%s\n' 'inconsistent-lock-rejected' > "$evidence/lock-results.txt"
