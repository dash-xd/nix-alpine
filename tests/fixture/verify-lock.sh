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
# Inspect expanded recipes before invoking the real resolver.
make -n -C "$checkout" verify-lock FLAKE="path:$fixture" > "$evidence/make-expanded.log"
grep -F 'tmp=$(mktemp -d)' "$evidence/make-expanded.log"
grep -F 'lock-metadata OUTPUT="$tmp/metadata.json"' "$evidence/make-expanded.log"
make -n -C "$checkout" lock-metadata FLAKE="path:$fixture" OUTPUT="$scratch/dry-run.json" >> "$evidence/make-expanded.log"
grep -F '"$tmp";' "$evidence/make-expanded.log"
test ! -e "$scratch/dry-run.json"
make -C "$checkout" lock-metadata FLAKE="path:$fixture" OUTPUT="$scratch/positive.json" NIX_ARGS=--no-update-lock-file
mkdir -p "$scratch/replacement"
printf '%s\n' '{ outputs = { self }: {}; }' > "$scratch/replacement/flake.nix"
sed -i "s@github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c@path:$scratch/replacement@" "$fixture/flake.nix"
grep -F "path:$scratch/replacement" "$fixture/flake.nix"
cp "$fixture/flake.lock" "$scratch/original.lock"
if make -C "$checkout" lock-metadata FLAKE="path:$fixture" OUTPUT="$scratch/negative.json" NIX_ARGS= >"$evidence/lock-mismatch.log" 2>&1; then
    echo 'Inconsistent dependency lock accepted' >&2
    exit 1
fi
cat "$evidence/lock-mismatch.log"
test ! -e "$scratch/negative.json"
cmp "$fixture/flake.lock" "$scratch/original.lock"
grep -F 'LOCK_MISMATCH:' "$evidence/lock-mismatch.log"
for target in show check build run develop materialize; do
    if make -C "$checkout" "$target" FLAKE="path:$fixture" TARGET=fixture-directory OUTPUT="$scratch/blocked" >"$evidence/blocked-$target.log" 2>&1; then
        echo "Unexpected execution: $target" >&2; exit 1
    fi
    grep -F 'LOCK_MISMATCH:' "$evidence/blocked-$target.log"
    test ! -e "$scratch/blocked"
done
mkdir -p "$scratch/empty"
printf '%s\n' '{ outputs = { self }: {}; }' > "$scratch/empty/flake.nix"
make -C "$checkout" lock-metadata FLAKE="path:$scratch/empty" OUTPUT="$evidence/input-free.json"
printf '%s\n' 'inconsistent-lock-rejected' > "$evidence/lock-results.txt"
