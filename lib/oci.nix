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
    ''}
    cd "$out"
    sha256sum "${archive}" > SHA256SUMS
  '';
in {
  inherit name output archive format;
}
