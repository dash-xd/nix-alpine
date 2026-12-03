#!/usr/bin/env bash
set -euo pipefail
if [[ -z "${PRIVATE_KEY:-}" ]]; then
  [[ -z "${AWS_ACCESS_KEY_ID:-}" && -z "${AWS_SECRET_ACCESS_KEY:-}" ]] || { echo CACHE_PUBLISH_INCOMPLETE >&2; exit 3; }
  exit 0
fi
[[ -n "$AWS_ACCESS_KEY_ID" && -n "$AWS_SECRET_ACCESS_KEY" && -n "$DESTINATION" && "$AWS_ACCESS_KEY_ID" != "$READ_ACCESS_KEY_ID" ]] || { echo CACHE_PUBLISH_CREDENTIALS >&2; exit 3; }
[[ "$DESTINATION" == s3://* && "$DESTINATION" != *secret-key=* && "$DESTINATION" != *$'\n'* ]] || { echo CACHE_PUBLISH_DESTINATION >&2; exit 3; }
# Resolve only caller-authorized output links using a credential-free container.
read -r -a targets <<< "$PUBLISH_PATHS"
(( ${#targets[@]} > 0 ))
paths=$(docker run --rm --network none --user root --entrypoint bash -e HOME=/root -e NIX_CONFIG='experimental-features = nix-command flakes' -v "$STORE:/nix" -v "$GITHUB_WORKSPACE:/workspace:ro" -w "/workspace/$WORKDIR" "$IMAGE" -c '
  set -euo pipefail
  for target in "$@"; do
    resolved=$(realpath -e -- "$target")
    [[ "$resolved" =~ ^/nix/store/[0-9a-z]{32}-[^/]+$ ]] || { echo CACHE_PUBLISH_PATH >&2; exit 3; }
    nix path-info "$resolved" >/dev/null
    printf "%s\n" "$resolved"
  done
' bash "${targets[@]}")
[[ -n "$paths" ]]
mapfile -t outputs <<< "$paths"
keydir=$(mktemp -d "${RUNNER_TEMP:?}/nix-publisher.XXXXXXXX")
trap 'rm -rf -- "$keydir"' EXIT
umask 077
printf '%s\n' "$PRIVATE_KEY" > "$keydir/key"
unset PRIVATE_KEY
docker run --rm --user root --entrypoint bash -e HOME=/root -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_EC2_METADATA_DISABLED=true -e DESTINATION -e PUBLISH_TIMEOUT -e NIX_CONFIG='experimental-features = nix-command flakes' -v "$STORE:/nix" -v "$keydir:/run/nix-publisher:ro" "$IMAGE" -c '
  set -euo pipefail
  for path in "$@"; do
    timeout --foreground "$PUBLISH_TIMEOUT" nix copy --to "$DESTINATION&secret-key=/run/nix-publisher/key" "$path"
  done
' bash "${outputs[@]}"
