{ pkgs }:
{ name, image, archive ? "${name}.tar", format }:
assert pkgs.lib.isDerivation image;
assert builtins.elem format [ "oci-archive" "docker-archive" ];
assert builtins.match "[a-zA-Z0-9][a-zA-Z0-9._-]*" archive != null;
let
  output = pkgs.runCommand "${name}-image-archive" {
    nativeBuildInputs = [ pkgs.gnutar pkgs.gzip pkgs.jq ];
  } ''
    mkdir -p "$out"
    cp -L "${image}" "$out/${archive}"
    tar -tf "$out/${archive}" > entries
    ${if format == "oci-archive" then ''
      grep -Ex '(\./)?oci-layout' entries
      grep -Ex '(\./)?index.json' entries
    '' else ''
      grep -Ex '(\./)?manifest.json' entries
      manifest_entry=$(grep -Ex '(\./)?manifest.json' entries)
      tar -xOf "$out/${archive}" "$manifest_entry" > manifest.json
      jq -e 'type == "array" and length == 1' manifest.json >/dev/null
      config_entry=$(jq -er '.[0].Config' manifest.json)
      tar -xOf "$out/${archive}" "$config_entry" > config.json
      jq -e '.os == "linux" and (.architecture == "arm64" or .architecture == "amd64")' config.json >/dev/null
      config_hash=$(sha256sum config.json | cut -d " " -f1)
      jq -n --arg image_id "sha256:$config_hash" --arg architecture "$(jq -r .architecture config.json)" --arg reference "$(jq -er '.[0].RepoTags[0]' manifest.json)" '{image_id:$image_id,architecture:$architecture,reference:$reference}' > "$out/image.json"
    ''}
    cd "$out"
    sha256sum "${archive}" > SHA256SUMS
  '';
in {
  inherit name output archive format;
}
