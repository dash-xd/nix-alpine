#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
case "$1" in
  build)
    [[ "$AWS_ACCESS_KEY_ID" == disposable-composite-reader ]]
    [[ "$AWS_SECRET_ACCESS_KEY" == disposable-composite-read-secret-35 ]]
    [[ -z "${PRIVATE_KEY:-}" && -z "${WRITE_SECRET:-}" ]]
    [[ ! -e /run/nix-publisher/key && ! -e /run/nix-shared-cache/private-key ]]
    [[ "$NIX_CONFIG" != *secret-key-files* ]]
    printf '%s\n' composite-fixture > /tmp/composite-fixture
    path=$(nix-store --add /tmp/composite-fixture)
    ln -s "$path" /workspace/composite-result
    printf '%s\n' builder-read-only-forwarding-passed > /workspace/.artifacts/composite-builder.txt
    ;;
  verify)
    cache=$2
    evidence=$3
    image=$4
    path=$(readlink "$GITHUB_WORKSPACE/composite-result")
    hash=${path#/nix/store/}
    hash=${hash%%-*}
    grep -F 'Sig: composite-fixture:' "$cache/$hash.narinfo" >/dev/null
    docker run --rm --network none --user root -e HOME=/root -e NIX_CONFIG='experimental-features = nix-command flakes' -v "$cache:/publication:ro" "$image" nix store verify --store file:///publication --trusted-public-keys "$PUBLIC_KEY" "$path"
    python3 "$root/volume-cache/check-archive-secrets.py" "$GITHUB_WORKSPACE/.nix-volume-cache/nix-store.tar.gz" "$GITHUB_WORKSPACE/.nix-volume-cache/nix-user-cache.tar.gz"
    bash "$root/volume-cache/guard.sh" validate "$GITHUB_WORKSPACE/.nix-volume-cache" "$(docker image inspect --format '{{.Id}}' "$image")"
    scratch=$(mktemp -d)
    trap 'rm -rf "$scratch"' EXIT
    python3 - "$scratch/leak.gz" <<'PY'
import gzip
import os
import sys
with gzip.open(sys.argv[1], "wb") as archive:
    archive.write(b"x" * (1024 * 1024 - 3))
    archive.write(os.environ["WRITE_SECRET"].encode())
PY
    rc=0
    python3 "$root/volume-cache/check-archive-secrets.py" "$scratch/leak.gz" || rc=$?
    [[ "$rc" == 3 ]]
    test -z "$(find "$RUNNER_TEMP" -maxdepth 1 -name 'nix-publisher.*' -print -quit)"
    grep -Fx builder-read-only-forwarding-passed "$evidence/composite-builder.txt"
    printf '%s\n' signed-publication-passed archive-credential-exclusion-passed scanner-boundary-negative-passed temporary-key-cleanup-passed > "$evidence/composite-results.txt"
    ;;
  *) exit 2 ;;
esac
