{ pkgs }:
{ profileName, manifest, static, runtime ? null, oci ? null, coreos ? null, all ? null, artifacts ? [] }:
let
  lib = pkgs.lib;
  capabilities = {
    "${profileName}-manifest" = manifest;
    "${profileName}-static" = static;
  } // lib.optionalAttrs (runtime != null) {
    "${profileName}-runtime" = runtime;
  } // lib.optionalAttrs (oci != null) {
    "${profileName}-oci" = oci;
  } // lib.optionalAttrs (coreos != null) {
    "${profileName}-coreos" = coreos;
  };
  realized = builtins.attrValues capabilities ++ artifacts;
  bundle = pkgs.runCommand "${profileName}-all" {} ''
    mkdir -p "$out"
    printf '%s\n' ${lib.escapeShellArgs (map toString realized)} > "$out/outputs"
  '';
in capabilities // {
  "${profileName}-all" = if all != null then all else bundle;
}
