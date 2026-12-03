{ pkgs }:

/* The consuming flake chooses the image and archive name. This helper does not
   infer tags or reconstruct paths from service names. */
{ name, image, archive ? null }:
let
  output = if archive == null then image else pkgs.runCommand "${name}-oci-archive" {} ''
    mkdir -p "$out"
    cp -L "${image}" "$out/${archive}"
  '';
in {
  inherit name output archive;
  format = "oci-archive";
}
