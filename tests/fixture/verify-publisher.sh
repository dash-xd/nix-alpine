#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
publisher="$root/volume-cache/publish.sh"
evidence=$(realpath -m "$1")
export IMAGE=$2
mkdir -p "$evidence"
scratch=$(mktemp -d)
export RUNNER_TEMP="$scratch"
export GITHUB_WORKSPACE="$scratch/workspace"
export LOCAL_TEST_CACHE="$scratch/cache"
export STORE="publisher-test-${GITHUB_RUN_ID:-local}-${GITHUB_RUN_ATTEMPT:-1}-$$"
owner="$STORE"
mkdir -p "$GITHUB_WORKSPACE" "$LOCAL_TEST_CACHE"
cleanup() {
  local rc=$? cleanup_rc=0
  trap - EXIT
  if [[ "$(docker volume inspect --format '{{index .Labels "nix-alpine.run"}}' "$STORE" 2>/dev/null || true)" == "$owner" ]]; then
    docker volume rm "$STORE" >/dev/null || cleanup_rc=$?
  fi
  sudo rm -rf -- "$scratch" || cleanup_rc=$?
  if [[ -e "$scratch" ]]; then cleanup_rc=1; fi
  if (( cleanup_rc == 0 )); then
    printf '%s\n' 'fixture-cleanup: passed' >> "$evidence/publisher-results.txt"
  fi
  if (( rc != 0 )); then exit "$rc"; fi
  exit "$cleanup_rc"
}
trap cleanup EXIT
docker volume create --label "nix-alpine.run=$owner" "$STORE" >/dev/null
export WORKDIR=. PUBLISH_PATHS=result PUBLISH_TIMEOUT=2m DESTINATION=file:///publication
export READ_ACCESS_KEY_ID=disposable-reader AWS_ACCESS_KEY_ID=disposable-writer AWS_SECRET_ACCESS_KEY=disposable-secret
# Generate a disposable signing key outside the ordinary builder.
docker run --rm --network none --user root -e HOME=/root -v "$scratch:/fixture" "$IMAGE" nix-store --generate-binary-cache-key fixture-1 /fixture/private /fixture/public
sudo chown "$(id -u):$(id -g)" "$scratch/private" "$scratch/public"
export PRIVATE_KEY="$(cat "$scratch/private")"
rm "$scratch/private"
docker run --rm --network none --user root -e HOME=/root -v "$STORE:/nix" -v "$GITHUB_WORKSPACE:/workspace" "$IMAGE" bash -c '
  set -eu
  test -z "${PRIVATE_KEY:-}"
  test -z "${AWS_SECRET_ACCESS_KEY:-}"
  test ! -e /run/nix-publisher/key
  printf fixture > /tmp/publisher-fixture
  path=$(nix-store --add /tmp/publisher-fixture)
  ln -s "$path" /workspace/result
'
: > "$evidence/publisher-results.txt"
reject() {
  local name=$1 diagnostic=$2 rc=0
  shift 2
  "$@" >"$evidence/$name.log" 2>&1 || rc=$?
  [[ "$rc" == 3 ]]
  grep -F "$diagnostic" "$evidence/$name.log"
  printf '%s\n' "$name: passed" >> "$evidence/publisher-results.txt"
}
reject reused-identity CACHE_PUBLISH_CREDENTIALS env AWS_ACCESS_KEY_ID="$READ_ACCESS_KEY_ID" bash "$publisher"
reject missing-write CACHE_PUBLISH_CREDENTIALS env AWS_SECRET_ACCESS_KEY= bash "$publisher"
reject non-store CACHE_PUBLISH_PATH env PUBLISH_PATHS=/etc/passwd bash "$publisher"
env PRIVATE_KEY= AWS_ACCESS_KEY_ID= AWS_SECRET_ACCESS_KEY= bash "$publisher"
bash "$publisher"
test -z "$(find "$scratch" -maxdepth 1 -name 'nix-publisher.*' -print -quit)"
path=$(readlink "$GITHUB_WORKSPACE/result")
hash=${path#/nix/store/}
hash=${hash%%-*}
grep -F "Sig: fixture-1:" "$LOCAL_TEST_CACHE/$hash.narinfo" >/dev/null
docker run --rm --network none --user root -e HOME=/root -e NIX_CONFIG='experimental-features = nix-command flakes' -v "$LOCAL_TEST_CACHE:/publication:ro" "$IMAGE" nix store verify --store file:///publication --trusted-public-keys "$(cat "$scratch/public")" "$path"
printf '%s\n' 'signed-publication: passed' 'success-cleanup: passed' >> "$evidence/publisher-results.txt"
# An unwritable destination must propagate failure and clean up the signing key.
mkdir "$scratch/failure"
mkdir "$scratch/failure/nix-cache-info"
rc=0
LOCAL_TEST_CACHE="$scratch/failure" bash "$publisher" >"$evidence/publication-failure.log" 2>&1 || rc=$?
test "$rc" -ne 0
test -z "$(find "$scratch" -maxdepth 1 -name 'nix-publisher.*' -print -quit)"
printf '%s\n' 'failure-propagation: passed' 'failure-cleanup: passed' 'builder-environment-isolated: passed' >> "$evidence/publisher-results.txt"
