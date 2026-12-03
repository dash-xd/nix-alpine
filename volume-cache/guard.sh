#!/usr/bin/env bash
set -euo pipefail

reject() { echo "$1" >&2; exit 3; }

case "$1" in
  validate)
    cd "$2"
    for file in nix-store.tar.gz nix-user-cache.tar.gz SHA256SUMS builder-image-id; do
      [[ -f "$file" && ! -L "$file" && -s "$file" ]] || reject "CACHE_MISSING: $file"
    done
    [[ "$(cat builder-image-id)" == "$3" ]] || reject CACHE_BUILDER_ID
    expected=$(sha256sum nix-store.tar.gz nix-user-cache.tar.gz)
    cmp -s SHA256SUMS <(printf '%s\n' "$expected") || reject CACHE_DIGEST
    gzip -t nix-store.tar.gz nix-user-cache.tar.gz || reject CACHE_ARCHIVE
    python3 "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/validate-archive.py" nix-store.tar.gz nix-user-cache.tar.gz
    ;;
  allocate)
    store=$2 cache=$3 owner=$4
    [[ "$store" != "$cache" ]] || reject CACHE_DUPLICATE_VOLUME
    [[ "$store" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+$ && "$cache" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+$ ]] || reject CACHE_VOLUME_NAME
    # Serialize cooperating allocations on the same runner account.
    lockdir="${XDG_RUNTIME_DIR:-$HOME/.cache}/nix-alpine"
    mkdir -p -m 0700 "$lockdir"
    exec 9>"$lockdir/volume-allocation.lock"
    flock -x 9
    volumes=$(docker volume ls --format '{{.Name}}')
    for volume in "$store" "$cache"; do
      if grep -Fxq "$volume" <<<"$volumes"; then
        reject "CACHE_VOLUME_EXISTS: $volume"
      fi
    done
    for volume in "$store" "$cache"; do
      docker volume create --label "nix-alpine.run=$owner" "$volume" >/dev/null
      [[ "$(docker volume inspect --format '{{index .Labels "nix-alpine.run"}}' "$volume")" == "$owner" ]] || reject CACHE_VOLUME_OWNER
    done
    ;;
  *) exit 2 ;;
esac
