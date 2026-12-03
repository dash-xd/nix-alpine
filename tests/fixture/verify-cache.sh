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
python3 - <<'PY'
import io
import tarfile

def member(name, kind=tarfile.REGTYPE, link=""):
    m = tarfile.TarInfo(name)
    m.type = kind
    m.linkname = link
    return m

cases = {
    "absolute": [member("/outside")],
    "traversal": [member("../outside")],
    "duplicate": [member("file"), member("./file")],
    "symlink-ancestor": [member("link", tarfile.SYMTYPE, "/outside"), member("link/file")],
    "reverse-ancestor": [member("link/file"), member("link", tarfile.SYMTYPE, "/outside")],
    "hardlink": [member("link", tarfile.LNKTYPE, "../outside")],
    "fifo": [member("fifo", tarfile.FIFOTYPE)],
}
for name, members in cases.items():
    with tarfile.open(name + ".tar.gz", "w:gz") as archive:
        for m in members:
            archive.addfile(m, io.BytesIO(b"") if m.isfile() else None)
with tarfile.open("valid-links.tar.gz", "w:gz") as archive:
    archive.addfile(member("file"), io.BytesIO(b""))
    archive.addfile(member("hardlink", tarfile.LNKTYPE, "file"))
    archive.addfile(member("symlink", tarfile.SYMTYPE, "/nix/store/example"))
PY
for name in absolute traversal duplicate symlink-ancestor reverse-ancestor hardlink fifo; do
  cp "$name.tar.gz" nix-store.tar.gz
  sha256sum nix-store.tar.gz nix-user-cache.tar.gz > SHA256SUMS
  reject "member-$name" CACHE_MEMBER validate "$scratch" fixture-image
done
cp valid-links.tar.gz nix-store.tar.gz
sha256sum nix-store.tar.gz nix-user-cache.tar.gz > SHA256SUMS
bash "$guard" validate "$scratch" fixture-image
printf '%s\n' 'valid-links: passed' >> "$evidence/cache-negative-results.txt"
reject duplicate-volume CACHE_DUPLICATE_VOLUME allocate "$store" "$store" "$owner"
docker volume create --label "nix-alpine.run=$owner" "$baseline" >/dev/null
docker run --rm --network none --user root -v "$baseline:/fixture" "$image" sh -c 'echo preserved > /fixture/sentinel'
reject existing-volume CACHE_VOLUME_EXISTS allocate "$store" "$baseline" "$owner"
if docker volume inspect "$store" >/dev/null 2>&1; then
  echo 'unexpected partial allocation' >&2
  exit 1
fi
docker run --rm --network none --user root -v "$baseline:/fixture:ro" "$image" sh -c 'test "$(cat /fixture/sentinel)" = preserved'
rc1=0
rc2=0
bash "$guard" allocate "$store" "$cache" "$owner" >"$evidence/allocate-first.log" 2>&1 &
pid1=$!
bash "$guard" allocate "$store" "$cache" "$owner" >"$evidence/allocate-second.log" 2>&1 &
pid2=$!
wait "$pid1" || rc1=$?
wait "$pid2" || rc2=$?
[[ "$rc1:$rc2" == 0:3 || "$rc1:$rc2" == 3:0 ]]
grep -F CACHE_VOLUME_EXISTS "$evidence"/allocate-*.log
printf '%s\n' 'concurrent-allocation: passed' >> "$evidence/cache-negative-results.txt"
for volume in "$store" "$cache"; do
  [[ "$(docker volume inspect --format '{{index .Labels "nix-alpine.run"}}' "$volume")" == "$owner" ]]
done
printf '%s\n' 'positive-validation: passed' 'positive-allocation: passed' 'unrelated-volume-preserved: passed' >> "$evidence/cache-negative-results.txt"
