#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
guard="$root/volume-cache/guard.sh"
evidence=$(realpath -m "$1")
image=$2
mkdir -p "$evidence"
scratch=$(mktemp -d)
prefix="nix-cache-test-${GITHUB_RUN_ID:-local}-${GITHUB_RUN_ATTEMPT:-1}-$$"
baseline="$prefix-baseline"
store="$prefix-store"
cache="$prefix-cache"
owner="$prefix"
cleanup() {
  for volume in "$baseline" "$store" "$cache"; do
    if [[ "$(docker volume inspect --format '{{index .Labels "nix-alpine.run"}}' "$volume" 2>/dev/null || true)" == "$owner" ]]; then
      docker volume rm "$volume" >/dev/null
    fi
  done
  rm -rf "$scratch"
}
trap cleanup EXIT
reject() {
  local name=$1 expected=$2 rc=0
  shift 2
  bash "$guard" "$@" >"$evidence/$name.log" 2>&1 || rc=$?
  [[ "$rc" == 3 ]]
  grep -F "$expected" "$evidence/$name.log"
  printf '%s\n' "$name: passed" >> "$evidence/cache-negative-results.txt"
}
: > "$evidence/cache-negative-results.txt"
cd "$scratch"
printf '%s\n' fixture > payload
tar -czf nix-store.tar.gz payload
tar -czf nix-user-cache.tar.gz payload
printf '%s\n' fixture-image > builder-image-id
sha256sum nix-store.tar.gz nix-user-cache.tar.gz > SHA256SUMS
cp SHA256SUMS original-sums
cp nix-store.tar.gz original-store
bash "$guard" validate "$scratch" fixture-image
reject wrong-image CACHE_BUILDER_ID validate "$scratch" wrong-image
printf '%s\n' extra >> SHA256SUMS
reject unexpected-entry CACHE_DIGEST validate "$scratch" fixture-image
cp original-sums SHA256SUMS
printf '%s\n' corruption >> nix-store.tar.gz
reject corrupted-digest CACHE_DIGEST validate "$scratch" fixture-image
printf '%s\n' invalid-gzip > nix-store.tar.gz
sha256sum nix-store.tar.gz nix-user-cache.tar.gz > SHA256SUMS
reject invalid-gzip CACHE_ARCHIVE validate "$scratch" fixture-image
cp original-store nix-store.tar.gz
cp original-sums SHA256SUMS
mv nix-user-cache.tar.gz saved-user
reject missing-archive CACHE_MISSING validate "$scratch" fixture-image
ln -s saved-user nix-user-cache.tar.gz
reject symlink-archive CACHE_MISSING validate "$scratch" fixture-image
rm nix-user-cache.tar.gz
mv saved-user nix-user-cache.tar.gz
bash "$guard" validate "$scratch" fixture-image
reject duplicate-volume CACHE_DUPLICATE_VOLUME allocate "$store" "$store" "$owner"
docker volume create --label "nix-alpine.run=$owner" "$baseline" >/dev/null
docker run --rm --network none --user root -v "$baseline:/fixture" "$image" sh -c 'echo preserved > /fixture/sentinel'
reject existing-volume CACHE_VOLUME_EXISTS allocate "$store" "$baseline" "$owner"
if docker volume inspect "$store" >/dev/null 2>&1; then
  echo 'unexpected partial allocation' >&2
  exit 1
fi
docker run --rm --network none --user root -v "$baseline:/fixture:ro" "$image" sh -c 'test "$(cat /fixture/sentinel)" = preserved'
bash "$guard" allocate "$store" "$cache" "$owner"
for volume in "$store" "$cache"; do
  [[ "$(docker volume inspect --format '{{index .Labels "nix-alpine.run"}}' "$volume")" == "$owner" ]]
done
printf '%s\n' 'positive-validation: passed' 'positive-allocation: passed' 'unrelated-volume-preserved: passed' >> "$evidence/cache-negative-results.txt"
